## Co-op over ENet, up to five players: one hosts, the others join by address. The host's world is the
## authority: a joining guest receives it as a snapshot and plays in it (their own save is never
## written meanwhile). Everyone sends where they are and what they're doing; everyone draws the others.
## An autoload, so the connection outlives the scene reloads that loading a world takes.
extends Node

const PORT := 24560
const MAX_GUESTS := 4
## How often each player sends where they are (per second).
const SEND_RATE := 20.0

enum Role { OFFLINE, HOST, GUEST }

var role := Role.OFFLINE
## Set on a guest once the host's world has arrived and been loaded.
var joined := false
## peer id -> latest state {pos, yaw, loop, air, body, mv, guard, lamp, shield, suit, float, drift, jet}
var others := {}
## Host: what each guest last said its pack holds, by peer id (see send_pack). A guest's dropped pack
## takes no more than this.
var packs := {}
## Guest: the hash of the pack last sent, so it is sent again only when it changes.
var _pack_sent := 0
var _send_timer := 0.0
## Who this player is across sessions (peer ids last only one): a number kept per install in KEY_PATH,
## or given by --key=<n>. Ships remember their builder by it, so it survives a save. In another's game
## the host gives each guest its key instead (game_key), against a token only that guest holds.
var key := 0
## Host: each guest's key, by peer id, from the token it presented (see _hello).
var keys := {}
const KEY_PATH := "user://player.cfg"
## Guest: the key the host gave this player in its game (0 until it says).
var game_key := 0
## Guest: where it joined, "address:port", so the host's token is kept per host.
var joined_at := ""
## Guest: the token each host issued this player, by "address:port" (kept in HOSTS_PATH).
var _tokens := {}
const HOSTS_PATH := "user://hosts.cfg"
## Host: the key behind each token it issued, by the token's hash (kept in GUESTS_PATH, section
## "hashed"). A token is a secret only the guest it was issued to holds, so no guest can play as another,
## and the host's file holds only hashes, so reading it gives no token away.
var _issued := {}
const GUESTS_PATH := "user://guests.cfg"
## Keys are whole numbers below this, so a save's JSON numbers hold them exactly.
const KEY_TOP := 2147483647

signal world_received(save: SaveData)
signal peers_changed
## v12 T5: the player list changed (names, colours, pings; see roster).
signal roster_changed
## v12 T5: someone came or went, by name (for the join and leave toasts).
signal player_joined(player_name: String)
signal player_left(player_name: String)
## v12 T5: this guest was sent away by the host, and why.
signal kicked(why: String)

## v12 T5: everyone in the game, by peer id: {name, color, ping (ms, -1 unknown), host}. The host keeps it
## (names checked by Lobby.unique_name) and sends it to every guest whenever it changes and every
## ROSTER_EVERY seconds with fresh pings.
var roster := {}
const ROSTER_EVERY := 2.0
var _roster_timer := 0.0
## How many players the host lets in (itself included; see host).
var max_players := Lobby.PLAYERS_RANGE.y
## v12 T5: the unix time each host was last joined, by "address:port" (HOSTS_PATH, section "recent").
var _recent := {}


func _ready() -> void:
	# --port=<n> hosts or joins on another port than PORT (so parallel co-op checks don't collide).
	var port := PORT
	key = _load_key()
	_tokens = _load_section(HOSTS_PATH, "tokens")
	_recent = _load_section(HOSTS_PATH, "recent")
	_issued = _load_issued()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--key=") and valid_key(arg.trim_prefix("--key=").to_int()):
			key = arg.trim_prefix("--key=").to_int()
		if arg.begins_with("--port=") and arg.trim_prefix("--port=").is_valid_int():
			port = int(arg.trim_prefix("--port="))
	for arg in OS.get_cmdline_user_args():
		if arg == "--host":
			host.call_deferred(port)
		elif arg.begins_with("--join="):
			join.call_deferred(arg.trim_prefix("--join="), port)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.connected_to_server.connect(func() -> void:
		var me := identity()
		_hello.rpc_id(1, str(_tokens.get(joined_at, "")), me.name, me.color))
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		others.erase(id)
		keys.erase(id)
		packs.erase(id)
		if roster.has(id):
			player_left.emit(str(roster[id].name))
			roster.erase(id)
			if role == Role.HOST:
				_send_roster()
			roster_changed.emit()
		peers_changed.emit())
	multiplayer.server_disconnected.connect(func() -> void:
		push_error("Lost the connection to the host; playing on alone.")
		role = Role.OFFLINE
		others.clear()
		roster.clear()
		multiplayer.multiplayer_peer = null
		roster_changed.emit()
		peers_changed.emit())


## Host a game on `port` for up to `players` (the host included, Lobby.PLAYERS_RANGE).
func host(port: int = PORT, players: int = MAX_GUESTS + 1) -> Error:
	players = clampi(players, Lobby.PLAYERS_RANGE.x, Lobby.PLAYERS_RANGE.y)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, players - 1)
	if err != OK:
		push_error("Could not host on port %d: %s" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	max_players = players
	var me := identity()
	roster = {1: {"name": me.name, "color": me.color, "ping": 0, "host": true}}
	roster_changed.emit()
	return OK


func join(address: String, port: int = PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		push_error("Could not join %s:%d: %s" % [address, port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	role = Role.GUEST
	# A new host (or the same one after a leave) has no word of our pack yet, even if it hasn't changed since.
	_pack_sent = 0
	joined_at = "%s:%d" % [address, port]
	_recent[joined_at] = int(Time.get_unix_time_from_system())
	_store(HOSTS_PATH, "recent", joined_at, _recent[joined_at])
	return OK


## Leave the game (host or guest): the connection closes and you're alone again.
func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	role = Role.OFFLINE
	joined = false
	game_key = 0
	others.clear()
	keys.clear()
	roster.clear()
	roster_changed.emit()


func is_guest() -> bool:
	return role == Role.GUEST


## This install's key, made the first time.
func _load_key() -> int:
	var cfg := ConfigFile.new()
	cfg.load(KEY_PATH)
	var k: Variant = cfg.get_value("player", "key", 0)
	if typeof(k) == TYPE_INT and valid_key(k):
		return k
	k = randi_range(1, KEY_TOP - 1)
	cfg.set_value("player", "key", k)
	cfg.save(KEY_PATH)
	return k


static func valid_key(k: int) -> bool:
	return k > 0 and k < KEY_TOP


## Every value of `section` in the config file at `path`, by key.
static func _load_section(path: String, section: String) -> Dictionary:
	var cfg := ConfigFile.new()
	var out := {}
	if cfg.load(path) == OK and cfg.has_section(section):
		for k: String in cfg.get_section_keys(section):
			out[k] = cfg.get_value(section, k)
	return out


## Write one value into the config file at `path`, keeping what else it holds (other sessions on this
## machine may have written it since).
static func _store(path: String, section: String, k: String, v: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(section, k, v)
	cfg.save(path)


## The hash a host keeps of token `t`: SHA-256, as hex.
static func token_hash(t: String) -> String:
	return t.sha256_text()


## Host: the issued keys by token hash. Files from before hashing kept raw tokens under "keys": they are
## hashed into "hashed" and the raw section is dropped.
static func _load_issued() -> Dictionary:
	var out := _load_section(GUESTS_PATH, "hashed")
	var raw := _load_section(GUESTS_PATH, "keys")
	if raw.is_empty():
		return out
	var cfg := ConfigFile.new()
	cfg.load(GUESTS_PATH)
	for t: String in raw:
		out[token_hash(t)] = raw[t]
		cfg.set_value("hashed", token_hash(t), raw[t])
	cfg.erase_section("keys")
	cfg.save(GUESTS_PATH)
	return out


## Whether `t` looks like a token a host issues: 32 hex digits.
static func valid_token(t: Variant) -> bool:
	return t is String and (t as String).length() == 32 and (t as String).is_valid_hex_number()


## A fresh secret token: 128 random bits.
static func new_token() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


## Host: a guest says who it is with the token this host issued it, or none the first time (a new token
## and key are issued then). A token already in the game (a copy of it) gets nothing.
@rpc("any_peer", "call_remote", "reliable")
func _hello(token: String, wanted_name: String, color: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if role != Role.HOST or keys.has(id):
		return
	# The name and colour are the guest's word: the host cleans the name, makes it unique, and keeps a
	# colour only when it's one of Lobby.COLORS.
	var taken := roster.values().map(func(r: Dictionary) -> String: return str(r.name))
	var given := Lobby.unique_name(wanted_name, taken)
	if given == "":
		kick(id, "Too many players with that name.")
		return
	var k := int(_issued.get(token_hash(token), 0)) if valid_token(token) else 0
	if k != 0 and keys.values().has(k):
		return
	if k == 0:
		token = new_token()
		k = randi_range(1, KEY_TOP - 1)
		while k == key or _issued.values().has(k):
			k = randi_range(1, KEY_TOP - 1)
		_issued[token_hash(token)] = k
		_store(GUESTS_PATH, "hashed", token_hash(token), k)
	keys[id] = k
	_welcome.rpc_id(id, token, k)
	roster[id] = {"name": given, "color": color if Lobby.valid_color(color) else 0, "ping": _ping(id), "host": false}
	player_joined.emit(given)
	_send_roster()
	roster_changed.emit()


## Guest: the host knows us by `k`; `token` is what to show it next time.
@rpc("authority", "call_remote", "reliable")
func _welcome(token: String, k: int) -> void:
	if role != Role.GUEST or not valid_token(token) or not valid_key(k):
		return
	game_key = k
	if _tokens.get(joined_at) != token:
		_tokens[joined_at] = token
		_store(HOSTS_PATH, "tokens", joined_at, token)


## v12 T5: this player's name and suit colour from the settings file: {name, color}.
static func identity() -> Dictionary:
	var s := SettingsPanel.load_settings()
	var n := Lobby.clean_name(s.get("name", ""))
	return {"name": n if n != "" else "Pilot", "color": int(s.color) if Lobby.valid_color(s.get("color")) else 0}


## v12 T5: the hosts joined lately, newest first ("address:port").
func recent_hosts() -> Array:
	return Lobby.recent(_recent)


## Host: the round trip to guest `id` in ms (-1 when unknown).
func _ping(id: int) -> int:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or role != Role.HOST:
		return -1
	var p := enet.get_peer(id)
	return int(p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if p != null else -1


## Host: the player list to every guest.
func _send_roster() -> void:
	if role == Role.HOST and multiplayer.multiplayer_peer != null:
		_roster.rpc(roster)


## Host, every frame: fresh pings into the list now and then.
func tick_roster(delta: float) -> void:
	if role != Role.HOST:
		return
	_roster_timer -= delta
	if _roster_timer > 0.0:
		return
	_roster_timer = ROSTER_EVERY
	for id: int in roster:
		if not roster[id].host:
			roster[id].ping = _ping(id)
	_send_roster()
	roster_changed.emit()


## Guest: the host's player list. Someone new in it, or gone from it, is announced.
@rpc("authority", "call_remote", "reliable")
func _roster(list: Dictionary) -> void:
	if role != Role.GUEST or not Lobby.valid_roster(list):
		return
	var me := multiplayer.get_unique_id()
	for id: int in list:
		if not roster.has(id) and id != me and not roster.is_empty():
			player_joined.emit(str(list[id].name))
	for id: int in roster:
		if not list.has(id):
			player_left.emit(str(roster[id].name))
	roster = list
	roster_changed.emit()


## Host: send guest `id` away, telling it why.
func kick(id: int, why: String = "The host sent you away.") -> void:
	if role != Role.HOST or id == 1 or multiplayer.multiplayer_peer == null:
		return
	_kicked.rpc_id(id, why.left(120))
	# A moment for the word to arrive before the line drops.
	get_tree().create_timer(0.3).timeout.connect(func() -> void:
		var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if enet != null and enet.get_peer(id) != null:
			enet.disconnect_peer(id))


@rpc("authority", "call_remote", "reliable")
func _kicked(why: String) -> void:
	if role != Role.GUEST:
		return
	kicked.emit(why.left(120))
	leave()


## v12 S4 in co-op: the host shows each boss telegraph and bolt fan to every guest (BossFx draws them
## there; the blows themselves still come by send_struck).
func send_boss_fx(ev: Dictionary) -> void:
	if role == Role.HOST and multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty():
		_boss_fx.rpc(ev)


@rpc("authority", "call_remote", "reliable")
func _boss_fx(ev: Dictionary) -> void:
	if role != Role.GUEST or not BossFx.valid(ev):
		return
	var main := get_tree().current_scene
	if main != null and main.has_method("boss_fx"):
		main.call("boss_fx", ev)


## The token the host at `at` ("address:port") issued this player, or "".
func token_for(at: String) -> String:
	return str(_tokens.get(at, ""))


## This player's key in the game it's in: the host's word for a guest, else its own.
func my_key() -> int:
	return game_key if role == Role.GUEST else key


## The key of a peer in this game (you, or a guest the host knows), else 0.
func key_of(peer: int) -> int:
	if role == Role.OFFLINE or peer == multiplayer.get_unique_id():
		return my_key()
	return keys.get(peer, 0)


## The peer in this game with key `k` (you, or a guest), else 0.
func peer_of(k: int) -> int:
	if k == 0:
		return 0
	if k == my_key():
		return multiplayer.get_unique_id()
	for id: int in keys:
		if keys[id] == k:
			return id
	return 0


## Host: a guest arrived; send them the world as it is now.
func _on_peer_connected(id: int) -> void:
	if role != Role.HOST:
		return
	var main := get_tree().current_scene
	if main == null or not main.has_method("snapshot"):
		return
	_receive_world.rpc_id(id, main.call("snapshot"))


@rpc("authority", "call_remote", "reliable")
func _receive_world(json: String) -> void:
	var r := SaveData.parse(json)
	if r.error != "":
		push_error("The host's world could not be read: %s" % r.error)
		return
	joined = true
	world_received.emit(r.data)


## Guest: ask the host to make a change to the world.
func request_op(op: Dictionary) -> void:
	_request_op.rpc_id(1, op)


@rpc("any_peer", "call_remote", "reliable")
func _request_op(op: Dictionary) -> void:
	if role != Role.HOST:
		return
	var main := get_tree().current_scene
	if main != null and main.has_method("host_op"):
		main.call("host_op", op, multiplayer.get_remote_sender_id())


## Host: a change was made; every guest makes it too.
func broadcast_op(op: Dictionary) -> void:
	_apply_op.rpc(op)


@rpc("authority", "call_remote", "reliable")
func _apply_op(op: Dictionary) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("apply_op"):
		main.call("apply_op", op)


var _tick_timer := 0.0


## Host, every second: the planet and factory state to every guest.
func send_world_tick(delta: float, state: Dictionary) -> void:
	if role != Role.HOST or others.is_empty():
		return
	_tick_timer -= delta
	if _tick_timer > 0.0:
		return
	_tick_timer = 1.0
	_world_tick.rpc(state)


@rpc("authority", "call_remote", "reliable")
func _world_tick(state: Dictionary) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("apply_world_tick") and joined:
		main.call("apply_world_tick", state)


## Host: a creature's blow lands on a guest; they block or take it on their side.
func send_struck(peer: int, cid: int, damage: float) -> void:
	_struck.rpc_id(peer, cid, damage)


@rpc("authority", "call_remote", "reliable")
func _struck(cid: int, damage: float) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("on_struck"):
		main.call("on_struck", cid, damage)


var _creature_timer := 0.0


## Host, ten times a second: every creature's place and doing, for the guests to draw.
func send_creatures(delta: float, list: Array) -> void:
	if role != Role.HOST or others.is_empty():
		return
	_creature_timer -= delta
	if _creature_timer > 0.0:
		return
	_creature_timer = 0.1
	_creatures.rpc(list)


@rpc("authority", "call_remote", "unreliable_ordered")
func _creatures(list: Array) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("apply_creatures") and joined:
		main.call("apply_creatures", list)


var _ship_timer := 0.0


## Host, twenty times a second: where every ship is.
func send_ships(delta: float, list: Array) -> void:
	if role != Role.HOST or others.is_empty():
		return
	_ship_timer -= delta
	if _ship_timer > 0.0:
		return
	_ship_timer = 1.0 / SEND_RATE
	_ships.rpc(list)


@rpc("authority", "call_remote", "unreliable_ordered")
func _ships(list: Array) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("apply_ships") and joined:
		main.call("apply_ships", list)


var _input_timer := 0.0


## Guest flying: send the stick and keys to the host, who flies the ship.
func send_ship_input(delta: float, sid: int, move: Vector3, turn: Vector2) -> void:
	_input_timer -= delta
	if _input_timer > 0.0:
		return
	_input_timer = 1.0 / SEND_RATE
	_ship_input.rpc_id(1, sid, move, turn)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _ship_input(sid: int, move: Vector3, turn: Vector2) -> void:
	var main := get_tree().current_scene
	if role == Role.HOST and main != null and main.has_method("on_ship_input"):
		main.call("on_ship_input", multiplayer.get_remote_sender_id(), sid, move, turn)


## Host: the world changed under everyone (a trip): send it to every guest again.
func send_world_to_all() -> void:
	var main := get_tree().current_scene
	if role != Role.HOST or main == null or not main.has_method("snapshot"):
		return
	var json: String = main.call("snapshot")
	for id: int in multiplayer.get_peers():
		_receive_world.rpc_id(id, json)


## Every frame: send our state now and then.
func send_state(delta: float, state: Dictionary) -> void:
	if role == Role.OFFLINE or (role == Role.GUEST and not joined):
		return
	_send_timer -= delta
	if _send_timer > 0.0:
		return
	_send_timer = 1.0 / SEND_RATE
	_state.rpc(state.pos, state.yaw, state.loop, state.air, state.body, state.mv, state.guard, state.lamp, state.shield, state.suit, bool(state.get("float", false)), float(state.get("drift", 0.0)), bool(state.get("jet", false)))


## Guest: tell the host what our pack holds whenever it changes, so a pack we drop is checked against it.
func send_pack(items: Dictionary) -> void:
	if role != Role.GUEST or not joined or items.hash() == _pack_sent:
		return
	_pack_sent = items.hash()
	_pack.rpc_id(1, items)


@rpc("any_peer", "call_remote", "reliable")
func _pack(items: Dictionary) -> void:
	if role == Role.HOST and Storage.valid_items(items):
		packs[multiplayer.get_remote_sender_id()] = items


## Host: what of `items` a guest `peer` can drop, by its last word on its pack (or all of it, bounded by
## weight in WorldOps, if it never said); what it dropped leaves that word, so a second drop can't copy it.
func guest_drop(peer: int, items: Dictionary) -> Dictionary:
	if not packs.has(peer):
		return items
	var out := Storage.clamp_to(items, packs[peer])
	packs[peer] = Inventory.pay(packs[peer], out)
	return out


## The moves a peer's copy can be told to play (see VoidPlayer.move).
const MOVES := ["", "swing", "hold", "heavy", "cancel", "dodge", "patch", "eat", "drink", "work", "kneel", "sit", "lie", "stand",
	"build", "weld", "pickup", "hit", "fall", "rise"]


## Whether `mv` is a well-formed move: [name, count, combo step, dodge x, dodge z].
static func valid_move(mv: Array) -> bool:
	return mv.size() == 5 and mv[0] is String and MOVES.has(mv[0]) and mv[1] is int and mv[2] is int \
		and int(mv[2]) >= 0 and int(mv[2]) < VoidCombat.COMBO_DAMAGE.size() and (mv[3] is float or mv[3] is int) \
		and (mv[4] is float or mv[4] is int) and Vector2(float(mv[3]), float(mv[4])).length() <= 1.01


## Whether `id` is a shield a peer's copy can strap on: none, or a Gear shield.
static func valid_shield(id: String) -> bool:
	return id == "" or (Gear.DEFS.has(id) and Gear.DEFS[id].slot == "shield")


## Whether `id` is a suit a peer's copy can wear: none, or a Gear suit the pilot has a colour for.
static func valid_suit(id: String) -> bool:
	return PilotRig.SUIT_COLORS.has(id) and (id == "" or (Gear.DEFS.has(id) and Gear.DEFS[id].slot == "suit"))


## Whether `drift` is a believable drift along a floating pilot's facing (m/s), for its copy's lean.
static func valid_drift(drift: float) -> bool:
	return is_finite(drift) and absf(drift) <= MAX_DRIFT


## The fastest drift a peer's copy is shown leaning into (m/s): past a jet's top speed.
const MAX_DRIFT := 40.0


## Whether `p` is well-formed game-wide progress from the host: {milestone, milestone_paid, beacon,
## beacon_paid}, each count in range and each part payment no more than its tier or phase takes.
static func valid_progress(p: Variant) -> bool:
	if typeof(p) != TYPE_DICTIONARY:
		return false
	for f: String in ["milestone", "beacon"]:
		var n: Variant = p.get(f)
		var top := Milestones.TIERS.size() if f == "milestone" else Beacon.PHASES.size()
		if typeof(n) != TYPE_INT or int(n) < 0 or int(n) > top:
			return false
		var paid: Variant = p.get(f + "_paid")
		if not Storage.valid_items(paid):
			return false
		var tiers: Array = Milestones.TIERS if f == "milestone" else Beacon.PHASES
		if Milestones.takes(int(n), {}, paid, tiers) != paid:
			return false
	return true


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, loop: int, air: bool, body: String, mv: Array, guard: bool, lamp: bool, shield: String, suit: String, floating: bool, drift: float, jet: bool) -> void:
	# Untrusted: a peer's claims about itself only move its own puppet, and only within the world.
	if not pos.is_finite() or pos.length() > 100000.0 or not is_finite(yaw) or loop < 0 or loop > 2 or not SolarSystem.BODIES.has(body) or not valid_move(mv) or not valid_shield(shield) or not valid_suit(suit) or not valid_drift(drift):
		return
	var id := multiplayer.get_remote_sender_id()
	var fresh := not others.has(id)
	others[id] = {"pos": pos, "yaw": yaw, "loop": loop, "air": air, "body": body, "mv": mv, "guard": guard, "lamp": lamp, "shield": shield, "suit": suit, "float": floating, "drift": drift, "jet": jet}
	if fresh:
		peers_changed.emit()
