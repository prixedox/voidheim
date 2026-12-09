## Playing together, the parts that are rules rather than wires: player names and suit colours (a
## player's word, checked by the host), the recent-hosts list, the host screen's limits and how a ping
## reads. Pure.
class_name Lobby
extends RefCounted

## The longest name shown over a player and in the list.
const NAME_MAX := 16
## A player's suit trim, picked in settings and shown over their head and in the player list.
const COLORS := [
	["Signal orange", Color(1.0, 0.55, 0.15)], ["Ice blue", Color(0.45, 0.8, 1.0)],
	["Moss green", Color(0.5, 0.9, 0.4)], ["Ember red", Color(1.0, 0.3, 0.25)],
	["Spore violet", Color(0.75, 0.5, 1.0)], ["Sun yellow", Color(1.0, 0.9, 0.3)],
	["Hull white", Color(0.92, 0.92, 0.95)], ["Teal", Color(0.25, 0.85, 0.75)],
]
## The host screen's player limit (the host counts as one).
const PLAYERS_RANGE := Vector2i(2, 5)
## Ports a host may open (above the well-known ones).
const PORT_RANGE := Vector2i(1024, 65535)
## How many hosts the join screen remembers.
const RECENT_MAX := 6
## A guest that keeps a name already taken gets this many tries at a number after it.
const SUFFIX_TRIES := 9


## A name as the host keeps it: printable letters, digits, spaces and a few marks, trimmed, squeezed and
## cut to NAME_MAX; "" when nothing usable is left.
static func clean_name(raw: Variant) -> String:
	if typeof(raw) != TYPE_STRING:
		return ""
	var out := ""
	var space := false
	for ch: String in (raw as String).strip_edges():
		var c := ch.unicode_at(0)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c >= 0xC0 and c <= 0x24F or "-_.'".contains(ch)
		if ch == " ":
			if not space and out != "":
				out += " "
			space = true
		elif ok:
			out += ch
			space = false
	return out.strip_edges().left(NAME_MAX).strip_edges()


## Whether `raw` is already a name the host would keep as it is.
static func valid_name(raw: Variant) -> bool:
	return typeof(raw) == TYPE_STRING and raw != "" and clean_name(raw) == raw


## The name a guest asking for `wanted` gets, given the names `taken` in the game: cleaned, a stand-in
## ("Pilot") when nothing is left, and a number after it while taken. "" when every try is taken.
static func unique_name(wanted: Variant, taken: Array) -> String:
	var base := clean_name(wanted)
	if base == "":
		base = "Pilot"
	var lower := taken.map(func(n: String) -> String: return n.to_lower())
	if not lower.has(base.to_lower()):
		return base
	for i in range(2, SUFFIX_TRIES + 2):
		var n := "%s %d" % [base.left(NAME_MAX - 3), i]
		if not lower.has(n.to_lower()):
			return n
	return ""


## Whether `i` is one of COLORS.
static func valid_color(i: Variant) -> bool:
	return typeof(i) == TYPE_INT and int(i) >= 0 and int(i) < COLORS.size()


## The colour for index `i`, the first one when it isn't valid.
static func color_of(i: Variant) -> Color:
	return COLORS[int(i)][1] if valid_color(i) else COLORS[0][1]


## v14 N2: what shows over player `id`'s pilot from its roster entry `who` ({name, color}, {} before the
## roster arrives): {name, color}, the name cleaned and "Player <id>" when there is none.
static func tag(who: Dictionary, id: int) -> Dictionary:
	var shown := clean_name(who.get("name", ""))
	return {"name": shown if shown != "" else "Player %d" % id, "color": color_of(who.get("color", 0))}


## Whether `address` looks like something to join: a host name or an IP, no spaces or port.
static func valid_address(address: Variant) -> bool:
	if typeof(address) != TYPE_STRING:
		return false
	var a := (address as String).strip_edges()
	if a == "" or a.length() > 253 or a.contains(" ") or a.contains("/"):
		return false
	if a.is_valid_ip_address():
		return true
	for part: String in a.split("."):
		if part == "" or part.length() > 63:
			return false
		for ch: String in part:
			if not (ch.is_valid_identifier() or ch.is_valid_int() or ch == "-"):
				return false
	return true


static func valid_port(p: Variant) -> bool:
	return typeof(p) == TYPE_INT and int(p) >= PORT_RANGE.x and int(p) <= PORT_RANGE.y


## "address:port" split back into [address, port]; [] when it isn't one.
static func split_host(at: String) -> Array:
	var i := at.rfind(":")
	if i <= 0:
		return []
	var port := at.substr(i + 1)
	if not port.is_valid_int() or not valid_port(int(port)) or not valid_address(at.left(i)):
		return []
	return [at.left(i), int(port)]


## The recent hosts, newest first: `seen` maps "address:port" to the unix time it was last joined.
static func recent(seen: Dictionary) -> Array:
	var at := seen.keys().filter(func(k: Variant) -> bool: return typeof(k) == TYPE_STRING and not split_host(k).is_empty())
	at.sort_custom(func(a: String, b: String) -> bool: return float(seen[a]) > float(seen[b]))
	return at.slice(0, RECENT_MAX)


## How a round trip of `ms` reads in the player list.
static func ping_text(ms: int) -> String:
	if ms < 0:
		return "—"
	return "%d ms" % ms


## The list's row colour for a ping: fine, slow or bad.
static func ping_color(ms: int) -> Color:
	if ms < 0 or ms < 80:
		return Color(0.6, 0.9, 0.6)
	return Color(1.0, 0.85, 0.4) if ms < 200 else Color(1.0, 0.45, 0.4)


## Whether `roster` (from the host) is well formed: peer id -> {name, color, ping, host}.
static func valid_roster(roster: Variant) -> bool:
	if typeof(roster) != TYPE_DICTIONARY or (roster as Dictionary).size() > PLAYERS_RANGE.y:
		return false
	for id: Variant in roster:
		var r: Variant = roster[id]
		if typeof(id) != TYPE_INT or typeof(r) != TYPE_DICTIONARY:
			return false
		if not valid_name(r.get("name")) or not valid_color(r.get("color")) or typeof(r.get("ping")) != TYPE_INT or typeof(r.get("host")) != TYPE_BOOL:
			return false
	return true
