## A creature: a many-legged body built in code, walking on the height field, with a small brain —
## wander (pausing to sniff and groom), notice you, chase, rear back to telegraph a strike, strike,
## recover. Crawler packs circle and send one in at a time, and a crawler may tunnel at you and surface in
## a cloud of dust; a grazer herd bolts together. Blows stagger it; a parry stuns it; at zero health it
## keels over and its drops are rolled.
class_name Creature
extends CharacterBody3D

enum State { WANDER, CHASE, WINDUP, RECOVER, STAGGER, DEAD, BURROW, EMERGE }

## Physics layer of creature bodies.
const LAYER := 4
## How long the white blink of a landed blow takes to fade (s).
const HIT_FLASH_S := 0.12

signal died(kind: String, at: Vector3)
## A strike lands on its target; the world resolves it.
signal struck(creature: Creature, damage: float)
## It rears back to strike (the world plays its wind-up sound).
signal telegraphed(creature: Creature)
## It starts heaving up out of the ground (the world plays the rumble).
signal surfacing(creature: Creature)
## A sound of its own at `at` (Creatures.event_sound): a glob thrown or landing, a dive under the ground.
signal sounded(sound: String, at: Vector3)
## A thief reached a dropped pack: the world hands it what it takes (`carried`).
signal stole(creature: Creature, cache: Node3D)

var kind: String
var def: Dictionary
## Its number in this world, the same for every player (given by the host).
var cid := 0
## A guest's copy of the host's creature: no brain, it goes where the host says and only animates.
var puppet := false
## Held by a boss's special (game/creatures/boss_brain.gd): its own brain waits, and it is drawn moving at
## held_speed while the special moves it.
var held := false
var held_speed := 0.0
## Who struck it last (peer id), so the kill's loot goes to them.
var last_hit_by := 0:
	set(id):
		last_hit_by = id
		if id != 0:
			struck_by[id] = true
## v14 Q3: everyone who struck it (peer id -> true), so the kill counts in each one's journal.
var struck_by := {}
## What a thief carries off from a dropped pack (item -> count); dropped where it dies.
var carried := {}
## Whose pack that was (player key), so what it drops is still theirs.
var carried_owner := 0
var _puppet_speed := 0.0
var gen: TerrainGen
## A vault guard's floor (it walks there, not on the ground above), and its id (Vaults guards); else NAN, "".
var floor_y := NAN
var guard_id := ""
var target: Node3D
## The pack or herd it came with, or null when alone.
var band: CreatureBand = null
## The colour of the ground's dust it throws up tunnelling and surfacing (set by the world).
var dust_color := Color(0.55, 0.47, 0.4)
## Which way it circles with its pack (1 or -1), and how long it still stands sniffing before wandering on.
var _spin := 1.0
var _idle_left := 0.0
var _dust_wait := 0.0
var hp: float
## Its health when whole (the world may toughen it past its kind's own).
var max_hp: float
## Share of its sight it has now, set by the world: a dust storm blinds it as it blinds you.
var sight_scale := 1.0
var state := State.WANDER
var _state_time := 0.0
var _stagger := 0.0
var _wander_to := Vector3.ZERO
var _phase := 0.0
var _legs: Array[Node3D] = []
## Each leg's knee, where the lower leg hangs and folds as the foot lifts.
var _knees: Array[Node3D] = []
## Scythes held up in front (a stalker's or the queen's): each one's shoulder, which swings the arm, and
## its elbow, where the blade folds; and how they are held at rest (a right shoulder's turn, the left
## mirroring it, and the elbow's).
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _arm_rest := Vector3.ZERO
var _elbow_rest := 0.0
## A legless body's parts (the wyrm's), head first and tail last, which _slither strings out along a wave;
## the wave's phase, and how far its front is reared (0 down, 1 fully up).
var _segments: Array[Node3D] = []
var _wave := 0.0
var _rise := 0.0
## 1 just hit, easing to 0: the body squashes and springs back.
var _flinch := 0.0
var _hit_overlay: StandardMaterial3D
var _hit_tween: Tween
## A shove from a blow (m/s), dying away quickly.
var _knock := Vector3.ZERO
var _body_pivot := Node3D.new()
## Leans the body with the ground under it, so it stands along a slope rather than level into it.
var _ground := Node3D.new()
## Between the ground lean and the body: rocks the body back from blows and sways it while staggered.
var _recoil := Node3D.new()
## Where the last blow came from in its own frame (x right, y ahead), and how hard it rocked it.
var _hit_from := Vector2(0, 1)
var _hit_power := 0.0
## Each leg's foot at rest, in _body_pivot space; and how far it is out to the side of its hip (signed),
## which is the lever a hip's roll raises it with.
var _foot_rest: Array[Vector3] = []
var _foot_out: Array[float] = []
## How far each foot is raised to meet the ground (m, smoothed), and how far the body sinks so the lowest
## foot reaches its ground.
var _plant: Array[float] = []
var _sink := 0.0
var _flash: ShaderMaterial
var _eye: StandardMaterial3D
## A boss's wind-up paints where its strike will land (see Creatures.strike_lands).
var _strike_marker: MeshInstance3D
## A head the dressing rides on (a stalker's, the queen's); a Spore Bloater's sacs, which pulse; a Vine
## Lurker's fronds, which sway; a glider's wing roots and tail; and how high a glider's dive or climb began.
var _head: MeshInstance3D
var _sacs: Array[MeshInstance3D] = []
var _fronds: Array[MeshInstance3D] = []
var _wings: Array[Node3D] = []
var _tail: MeshInstance3D
var _dive_from := 0.0
var _last_yaw := 0.0
## A spitter's throat sac, which swells through its wind-up; a thief's bundle; a borer's auger, which spins.
var _gullet: MeshInstance3D
var _auger: MeshInstance3D
## v12 motion: where the head is turned (yaw, pitch), each one's own breathing phase, and how far a strike's
## stretch has to go.
var _look := Vector2.ZERO
var _breath := randf() * TAU
var _stretch := 0.0


func _init(creature_kind: String, terrain: TerrainGen, hunting: Node3D) -> void:
	kind = creature_kind
	def = Creatures.DEFS[kind]
	gen = terrain
	target = hunting
	hp = def.hp
	max_hp = hp
	collision_layer = LAYER
	# The world, and shut airlocks' bars (v14 PT18).
	collision_mask = 1 | Base.CREATURE_BAR


func _ready() -> void:
	var size: float = def.size
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45 * size
	shape.height = 1.6 * size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.rotation.x = PI / 2
	col.position.y = 0.5 * size
	add_child(col)
	add_child(_ground)
	_ground.add_child(_recoil)
	_recoil.add_child(_body_pivot)
	_build(size)
	_plant.resize(_legs.size())
	_plant.fill(0.0)
	_wander_to = position
	# A lurker starts hidden in the ground, waiting.
	if def.get("lurk", false) and not puppet:
		_enter(State.BURROW)


func _build(size: float) -> void:
	# Each one its own shade of its kind: a few steps darker or paler, a touch warmer or cooler.
	var step := posmod(hash(cid), 5) - 2
	var tone: Color = (TONES[kind] as Color).lightened(0.07 * step) if step > 0 else (TONES[kind] as Color).darkened(-0.09 * step)
	tone.h = fposmod(tone.h + step * 0.012, 1.0)
	# Crawlers' plates are dusty and dull; the rest of the bugs shine.
	var rough := 0.62 if _is_crawler() else 0.4
	var shell := _shell(tone, rough)
	var under := _shell(tone.darkened(0.45), 0.7)
	var world: String = def.get("body", "outhold")
	if world == "cinder":
		# Cinder's kind run hot: magma glows in the seams between their plates.
		under = Surface.make(_pattern(), tone.darkened(0.6), 0.7, 0.1)
		under.set_shader_parameter("glow_color", Color(1.0, 0.4, 0.08))
		under.set_shader_parameter("glow", 0.7)
	elif world == "verdance":
		# Verdance's are grown more than hatched: soft violet hide, teal light pulsing in the seams.
		shell = _shell(tone, 0.75, 0.0)
		under = Surface.make(_pattern(), tone.darkened(0.35), 0.8, 0.0)
		under.set_shader_parameter("glow_color", Color(0.3, 1.0, 0.7))
		under.set_shader_parameter("glow", 0.45)
	elif world == "shard_belt":
		# The warship's machines: gunmetal plates over a cold blue light.
		shell = _shell(tone, 0.3, 0.75)
		under = Surface.make(_pattern(), tone.darkened(0.4), 0.4, 0.6)
		under.set_shader_parameter("glow_color", Color(0.3, 0.6, 1.0))
		under.set_shader_parameter("glow", 0.6)
	elif world == "rime":
		# Rime's are rimed: glassy, ice-pale plates over a frost-blue glow.
		shell = _shell(tone.lightened(0.1), 0.12, 0.35)
		under = Surface.make(_pattern(), tone.darkened(0.2), 0.3, 0.2)
		under.set_shader_parameter("glow_color", Color(0.35, 0.7, 1.0))
		under.set_shader_parameter("glow", 0.25)
	elif kind == "night_crawler":
		under = Surface.make(_pattern(), tone.darkened(0.4), 0.7, 0.1)
		under.set_shader_parameter("glow_color", Color(0.45, 0.2, 0.9))
		under.set_shader_parameter("glow", 0.35)
	_flash = Surface.make(_pattern(), tone.lightened(0.15), rough, 0.1)
	_flash.set_shader_parameter("glow_color", Color(1.0, 0.35, 0.15))
	var eye := StandardMaterial3D.new()
	eye.albedo_color = EYES.get(kind, Color(1.0, 0.8, 0.2))
	eye.emission_enabled = true
	eye.emission = eye.albedo_color
	eye.emission_energy_multiplier = 2.5
	# Glossy, so a grazer's dark eyes catch the light.
	eye.roughness = 0.2
	_eye = eye
	if def.get("boss", false):
		_aura(size, EYES.get(kind, Color(1.0, 0.3, 0.2)))
		_strike_marker = _strike_area()
		add_child(_strike_marker)
	# Legs are modelled fat and stretched thin, so their pattern is taken coarser to stay in proportion.
	var limbs := {"Shell": Surface.material(_pattern(), tone, rough, 0.1, 0.15), "Under": Surface.material(_pattern(), tone.darkened(0.45), 0.7, 0.1, 0.15), "Eye": eye}
	# Each kind is built after its concept render; variants of a kind wear its model.
	match Creatures.shape(kind):
		"glider":
			_build_glider(size, shell, under, eye)
		"grazer":
			_build_grazer(size, shell, under, eye, limbs)
		"crawler":
			_build_crawler(size, shell, under, eye, limbs)
		"stalker":
			_build_stalker(size, tone, shell, under, eye, limbs)
		"queen":
			_build_queen(size, shell, eye, limbs)
		"titan":
			_build_titan(size, tone, eye, limbs)
		_:
			assert(kind == "rime_wyrm", "no model for creature kind %s" % kind)
			_build_wyrm(size, tone, eye)
	_dress_kind(size, tone, under)


## The new worlds' kinds wear the body of the kind they're modelled on, and dressing of their own over it
## (tools/blender/dressing.py) so each reads as itself at a glance.
func _dress_kind(size: float, tone: Color, under: Material) -> void:
	var plate := _shell(tone.lightened(0.15), 0.3, 0.8)
	match kind:
		"bloat_crawler":
			var sac := _glow(Color(0.55, 0.9, 0.3), 1.2)
			for i in 3:
				_sacs.append(_dress("bloat_sac_%d" % i, {"Sac": sac, "Under": under}, _body_pivot, size))
		"vine_stalker":
			var leaf := _shell(tone.lerp(Color(0.18, 0.45, 0.2), 0.6), 0.85, 0.0)
			for i in 4:
				_fronds.append(_dress("vine_frond_%d" % i, {"Frond": leaf}, _body_pivot, size))
		"shard_crawler":
			_dress("shard_cluster", {"Crystal": _glow(Color(0.5, 0.75, 1.0), 1.6)}, _body_pivot, size)
		"hulk_stalker":
			_dress("hulk_plating", {"Plate": plate}, _body_pivot, size)
			_dress("hulk_visor", {"Visor": _glow(Color(0.3, 0.65, 1.0), 3.0), "Plate": plate}, _head, 1.0)
		"bloom_mother":
			var petal := Surface.make(_pattern(), tone.lightened(0.2), 0.6, 0.0)
			petal.set_shader_parameter("glow_color", Color(0.3, 1.0, 0.7))
			petal.set_shader_parameter("glow", 0.8)
			_dress("bloom_crown", {"Petal": petal, "Core": _glow(Color(0.6, 1.0, 0.7), 2.5)}, _head, 1.0)
		"hulk_core":
			_dress("core_plating", {"Plate": plate, "Core": _glow(Color(0.35, 0.75, 1.0), 3.0)}, _body_pivot, size)
		"dune_borer", "frost_borer", "drift_borer":
			var bit := _shell(tone.lightened(0.3), 0.25, 0.6) if kind != "dune_borer" else _shell(tone.darkened(0.2), 0.45, 0.4)
			_auger = _dress("borer_auger", {"Plate": bit, "Under": under}, _body_pivot, size)
			_dress("borer_ridge", {"Plate": bit}, _body_pivot, size)
		"rag_scuttler":
			var rag := _shell(Color(0.45, 0.38, 0.3), 0.9, 0.0)
			_dress("scuttler_bundle", {"Rag": rag, "Plate": _shell(Color(0.5, 0.5, 0.52), 0.4, 0.7)}, _body_pivot, size)
		"slag_spitter", "spore_spitter", "grit_spitter":
			var sac_glow: Color = {"slag_spitter": Color(1.0, 0.45, 0.08), "spore_spitter": Color(0.55, 1.0, 0.45)}.get(kind, Color(0.95, 0.8, 0.35))
			_gullet = _dress("spitter_sac", {"Sac": _glow(sac_glow, 1.4), "Under": under}, _body_pivot, size)
		"hulk_sentry":
			_dress("sentry_turret", {"Plate": plate, "Visor": _glow(Color(0.3, 0.65, 1.0), 3.0)}, _body_pivot, size)
		"cinder_hound", "rime_howler", "thorn_hound", "snow_lurker":
			var spine: Material = _glow(Color(1.0, 0.4, 0.08), 1.2) if kind == "cinder_hound" else _shell(tone.lightened(0.35), 0.1, 0.4)
			if kind == "thorn_hound":
				spine = _shell(Color(0.3, 0.55, 0.2), 0.7, 0.0)
			_dress("hound_spines", {"Spine": spine}, _body_pivot, size)


## A dressing part `mesh` on `on` at its modelled anchor, scaled by `size` (1 on a head, already scaled).
func _dress(mesh: String, paint: Dictionary, on: Node3D, size: float) -> MeshInstance3D:
	var m := _dressed(mesh, paint)
	m.position = (_anchors[mesh] as Vector3) * size
	m.scale = Vector3.ONE * size
	on.add_child(m)
	return m


## A lit material: sacs, crystals, visors and cores glow from within.
func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	return m


## The canopy glider of Verdance: a flat ray of a body with four eyes, broad wings of membrane on ribs
## that it beats from their roots, and a whip of a tail.
func _build_glider(size: float, shell: Material, under: Material, eye: Material) -> void:
	var membrane := StandardMaterial3D.new()
	# Each flyer's wings take its world's colour: Verdance green, Outhold dust, Cinder ember.
	var wing: Color = {"dust_kite": Color(0.75, 0.6, 0.38), "ash_kite": Color(0.9, 0.35, 0.1)}.get(kind, Color(0.35, 0.8, 0.65))
	membrane.albedo_color = Color(wing.r, wing.g, wing.b, 0.72)
	membrane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	membrane.cull_mode = BaseMaterial3D.CULL_DISABLED
	membrane.emission_enabled = true
	membrane.emission = wing * 0.5
	membrane.roughness = 0.6
	var paint := {"Shell": shell, "Under": under, "Eye": eye, "Membrane": membrane}
	_dress("glider_body", paint, _body_pivot, size)
	for side: float in [-1.0, 1.0]:
		var root := Node3D.new()
		root.position = (_anchors["glider_wing"] as Vector3) * Vector3(side, 1.0, 1.0) * size
		_body_pivot.add_child(root)
		root.add_child(_mirrored("glider_wing", paint, side, size))
		_wings.append(root)
	_tail = _dress("glider_tail", paint, _body_pivot, size)


## A crawler, after art_refs/concepts/crawler.jpeg: a low body under thick plates, a head of eyes over
## hooked mandibles, and six legs rising to a high knee and coming down on a claw.
func _build_crawler(size: float, shell: Material, under: Material, eye: Material, limbs: Dictionary) -> void:
	_part("crawler_body", {"Shell": shell, "Under": under, "Eye": eye}, Vector3.ZERO, size)
	_head = _part("crawler_head", {"Shell": _flash, "Under": under, "Eye": eye}, Vector3(0, 0.43, 0.72) * size, size)
	_legs_from(CRAWLER_LEGS, Vector2(0.36, 0.36), "crawler_leg", 0.08, limbs, size)


## A crawler's front, middle and rear legs at size 1: the hip's place along the body, then the knee and
## the foot from the hip on the right side (the left mirrors them). Thighs and shins come out about as
## long as they are modelled (THIGH and SHIN in tools/blender/creatures.py), so they barely stretch.
const CRAWLER_LEGS := [
	[0.38, Vector3(0.38, 0.32, 0.26), Vector3(0.62, -0.36, 0.62)],
	[0.17, Vector3(0.46, 0.32, 0.02), Vector3(0.86, -0.36, 0.04)],
	[-0.04, Vector3(0.38, 0.32, -0.28), Vector3(0.62, -0.36, -0.66)],
]


## A stalker, after art_refs/concepts/stalker.jpeg: a long plated abdomen, a chest reared up into a neck
## under a narrow head, two scythes held high, and four long legs rising to a knee.
func _build_stalker(size: float, tone: Color, shell: Material, under: Material, eye: Material, limbs: Dictionary) -> void:
	# The blades are pale bone, a little of the body's colour in them.
	var blade := _shell(tone.lerp(Color(0.86, 0.85, 0.8), 0.75), 0.35)
	var paint := {"Shell": shell, "Under": under, "Eye": eye, "Blade": blade}
	_part("stalker_body", paint, Vector3.ZERO, size)
	_head = _part("stalker_head", {"Shell": _flash, "Under": under, "Eye": eye, "Blade": blade}, Vector3(0, 1.47, 0.38) * size, size)
	# Arms leant forward and out, the blades turned back to hang straight down.
	_arm_rest = Vector3(0.55, 0.0, -0.18)
	_elbow_rest = -0.6
	for side: float in [-1.0, 1.0]:
		_scythe(side, Vector3(0.13, 0.95, 0.27), 0.46, "stalker", paint, size)
	_legs_from(STALKER_LEGS, Vector2(0.19, 0.58), "stalker_leg", 0.085, limbs, size)


## A stalker's front and rear legs at size 1, as CRAWLER_LEGS: thighs and shins come out about as long as
## they are modelled (STALKER_THIGH and STALKER_SHIN in tools/blender/creatures.py).
const STALKER_LEGS := [
	[0.1, Vector3(0.42, 0.06, 0.16), Vector3(0.62, -0.58, 0.44)],
	[-0.08, Vector3(0.4, 0.06, -0.2), Vector3(0.6, -0.58, -0.5)],
]


## The Rift Queen, after art_refs/concepts/boss_queen.jpeg: a great banded abdomen under tall blunt spines
## with magma-red light in its seams, an armoured thorax on six long legs with black joints, two massive
## scythes, and a head crowned with a ribbed crest and horns over a cluster of glowing eyes.
func _build_queen(size: float, shell: Material, eye: Material, limbs: Dictionary) -> void:
	var under := _shell(Color(0.08, 0.06, 0.07), 0.6)
	# The Bloom Mother's seams glow Verdance's teal where the Rift Queen's run magma-red.
	var green: bool = def.get("body", "outhold") == "verdance"
	var seams := Surface.make(_pattern(), Color(0.1, 0.4, 0.3) if green else Color(0.45, 0.08, 0.04), 0.6)
	seams.set_shader_parameter("glow_color", Color(0.3, 1.0, 0.7) if green else Color(1.0, 0.3, 0.12))
	seams.set_shader_parameter("glow", 2.2)
	var paint := {"Shell": shell, "Under": under, "Eye": eye, "Glow": seams}
	_part("queen_body", paint, Vector3.ZERO, size)
	_head = _part("queen_head", {"Shell": _flash, "Under": under, "Eye": eye}, Vector3(0, 0.8, 0.58) * size, size)
	# Arms reached forward and out, the great blades turned back to hang down in front.
	_arm_rest = Vector3(1.0, 0.0, -0.3)
	_elbow_rest = -1.05
	for side: float in [-1.0, 1.0]:
		_scythe(side, Vector3(0.26, 0.62, 0.5), 0.6, "queen", paint, size)
	_legs_from(QUEEN_LEGS, Vector2(0.36, 0.52), "queen_leg", 0.08, {"Shell": limbs.Shell, "Under": under}, size)


## The queen's legs at size 1, as CRAWLER_LEGS (QUEEN_THIGH and QUEEN_SHIN in tools/blender/creatures.py).
const QUEEN_LEGS := [
	[0.3, Vector3(0.48, 0.24, 0.32), Vector3(0.85, -0.52, 0.85)],
	[0.06, Vector3(0.58, 0.26, 0.02), Vector3(1.12, -0.52, 0.08)],
	[-0.18, Vector3(0.48, 0.24, -0.3), Vector3(0.88, -0.52, -0.85)],
]


## The Ember Titan, after art_refs/concepts/boss_titan.jpeg: a humped beast of black basalt plates with
## lava glowing in the cracks between them, a heavy head slung low in front between two curling horns,
## and six pillar legs on clawed feet.
func _build_titan(size: float, tone: Color, eye: Material, limbs: Dictionary) -> void:
	# Matte rock, and the lava under it bright enough to light the cracks.
	# The Hulk Core is the warship's machine: gunmetal over a cold blue light, not basalt over lava.
	var machine: bool = def.get("body", "outhold") == "shard_belt"
	var rock := _shell(tone, 0.35, 0.75) if machine else _shell(tone, 0.75)
	var lava := Surface.make(_pattern(), Color(0.1, 0.25, 0.6) if machine else Color(0.6, 0.18, 0.04), 0.5)
	lava.set_shader_parameter("glow_color", Color(0.3, 0.65, 1.0) if machine else Color(1.0, 0.36, 0.06))
	lava.set_shader_parameter("glow", 2.4)
	_part("titan_body", {"Shell": rock, "Under": lava, "Eye": eye}, Vector3.ZERO, size)
	_head = _part("titan_head", {"Shell": _flash, "Under": lava, "Eye": eye}, Vector3(0, 0.98, 0.64) * size, size)
	var legs := {"Shell": Surface.material(_pattern(), tone, 0.75, 0.1, 0.15), "Under": lava}
	_legs_from(TITAN_LEGS, Vector2(0.55, 0.95), "titan_leg", 0.2, legs, size)


## The titan's legs at size 1, as CRAWLER_LEGS (TITAN_THIGH and TITAN_SHIN in tools/blender/creatures.py).
const TITAN_LEGS := [
	[0.3, Vector3(0.32, -0.08, 0.2), Vector3(0.52, -0.95, 0.42)],
	[-0.1, Vector3(0.38, -0.02, 0.0), Vector3(0.72, -0.95, 0.0)],
	[-0.45, Vector3(0.32, -0.05, -0.18), Vector3(0.56, -0.95, -0.44)],
]


## The Rime Wyrm, after art_refs/concepts/boss_wyrm.jpeg: a long larva of ice blocks over a deep blue glow,
## crystals up its back and short legs under it, behind a white helmet of a head over a jaw of ice fangs.
## It doesn't step: _slither lays it along a wave that runs down its body as it goes.
func _build_wyrm(size: float, tone: Color, eye: Material) -> void:
	# Pale, frosted ice rather than the glassy plates of Rime's smaller kind.
	var shell := _shell(tone, 0.3, 0.05)
	var glow := Surface.make(_pattern(), Color(0.04, 0.18, 0.5), 0.3, 0.2)
	glow.set_shader_parameter("glow_color", Color(0.08, 0.4, 1.0))
	glow.set_shader_parameter("glow", 1.5)
	var ice := _shell(Color(0.72, 0.9, 1.0), 0.08, 0.3)
	var paint := {"Shell": shell, "Under": glow, "Eye": eye, "Ice": ice, "Cap": _shell(Color(0.9, 0.93, 0.96), 0.3)}
	# Its white helmet is what flares frost-blue as it rears to strike.
	_flash = Surface.make(_pattern(), Color(0.9, 0.93, 0.96), 0.3, 0.1)
	_flash.set_shader_parameter("glow_color", Color(0.4, 0.8, 1.0))
	for i in WYRM_SEGMENTS + 2:
		var mesh := "wyrm_segment_%d" % ((i * 2) % 3)
		if i == 0:
			mesh = "wyrm_head"
		elif i == WYRM_SEGMENTS + 1:
			mesh = "wyrm_tail"
		var part := Node3D.new()
		_body_pivot.add_child(part)
		var m := _dressed(mesh, paint.merged({"Cap": _flash}, true) if i == 0 else paint)
		m.scale = Vector3.ONE * size
		part.add_child(m)
		_segments.append(part)
	_slither(0.0, 0.0)


## The wyrm's body segments between head and tail, and their spacing at size 1 (WYRM_STEP in
## tools/blender/creatures.py).
const WYRM_SEGMENTS := 10
const WYRM_STEP := 0.2


## Strings the wyrm out from its head, each part a step behind the last: curled up at rest, and on the move
## bent by a wave that runs back down its body; through a wind-up its front rears up off the ground, and the
## strike throws its head forward and down.
func _slither(delta: float, speed: float) -> void:
	var size := float(def.size)
	_wave += delta * (0.15 + speed * 0.5)
	# Each joint turns a little on the one ahead of it: at rest they all turn one way, curling it up to its
	# right, and on the move a wave of turning runs back down it.
	var moving := minf(1.0, speed / 2.0)
	var curl := lerpf(-0.28, 0.0, moving)
	var sway := lerpf(0.05, 0.2, moving)
	var wavelength := lerpf(0.32, 0.6, moving)
	var rise := 0.0
	if state == State.WINDUP:
		rise = ease(_state_time / float(def.windup), 0.5)
	elif state == State.STAGGER:
		rise = 0.2 * absf(sin(_state_time * 14.0))
	_rise = lerpf(_rise, rise, minf(1.0, delta * 10.0))
	var lunge := sin(_state_time / 0.35 * PI) if state == State.RECOVER and _state_time < 0.35 else 0.0
	# Joints between the parts: the back of the head, the back of each segment, and behind the tail.
	var joints: Array[Vector3] = []
	var at := Vector3(0, 0, (0.55 + 0.5 * lunge) * size)
	var heading := 0.0
	for i in _segments.size():
		var lift := (0.9 * _rise - 0.1 * lunge) * size * pow(maxf(0.0, 1.0 - i / 4.0), 2.0)
		joints.append(Vector3(at.x, maxf(0.0, lift), at.z))
		at -= Vector3(sin(heading), 0, cos(heading)) * WYRM_STEP * size
		heading += curl + sway * sin(_wave * PI - i * wavelength)
	var last := _segments.size() - 1
	for i in _segments.size():
		# The head and the tail sit on their joints, each segment between two, all facing the joint ahead.
		var front: Vector3 = joints[maxi(0, i - 1)]
		var back: Vector3 = joints[maxi(1, i)]
		var along := front - back
		_segments[i].position = front if i == 0 or i == last else (front + back) / 2.0
		var pitch := -atan2(along.y, Vector2(along.x, along.z).length()) - (0.35 * _rise if i == 0 else 0.0)
		_segments[i].rotation = Vector3(pitch, atan2(along.x, along.z), 0.0)


## Legs laid out from `table` (as CRAWLER_LEGS), the hips `hip.x` out from the middle and `hip.y` up: a
## `<limb>_upper` thigh and a `<limb>_lower` shin each, modelled `radius` thick.
func _legs_from(table: Array, hip: Vector2, limb: String, radius: float, paint: Dictionary, size: float) -> void:
	for leg: Array in table:
		for side: float in [-1.0, 1.0]:
			var mirror := Vector3(side, 1.0, 1.0)
			var joint := Node3D.new()
			joint.position = Vector3(side * hip.x, hip.y, leg[0]) * size
			_body_pivot.add_child(joint)
			var knee: Vector3 = leg[1] * mirror * size
			_limb(joint, Vector3.ZERO, knee, radius * size, limb + "_upper", paint)
			_legs.append(joint)
			_knees.append(_knee(joint, knee, leg[2] * mirror * size, radius * size, limb + "_lower", paint))
			_foot_rest.append(joint.position + leg[2] * mirror * size)
			_foot_out.append(leg[2].x * side * size)


## A scythe on the `side` (1 right, -1 left): the `<model>_arm` up from its shoulder at `at` (the right
## one's) to an elbow `reach` along it, and the `<model>_blade` hung from the elbow, held as _arm_rest and
## _elbow_rest say.
func _scythe(side: float, at: Vector3, reach: float, model: String, paint: Dictionary, size: float) -> void:
	var shoulder := Node3D.new()
	shoulder.position = at * Vector3(side, 1.0, 1.0) * size
	shoulder.rotation = _arm_rest * Vector3(1.0, side, side)
	_body_pivot.add_child(shoulder)
	shoulder.add_child(_mirrored(model + "_arm", paint, side, size))
	var elbow := Node3D.new()
	elbow.position = Vector3(0, reach, 0) * size
	elbow.rotation.x = _elbow_rest
	shoulder.add_child(elbow)
	elbow.add_child(_mirrored(model + "_blade", paint, side, size))
	_arms.append(shoulder)
	_elbows.append(elbow)


## A part modelled for the right side, mirrored for the left (`side` -1).
func _mirrored(mesh: String, paint: Dictionary, side: float, size: float) -> MeshInstance3D:
	var m := _dressed(mesh, paint)
	m.scale = Vector3(side, 1.0, 1.0) * size
	return m


## A grazer, after art_refs/concepts/grazer.jpeg: a deep round body of striped sandy hide paling to the
## belly (its tone is the belly's; the hide's darker shade and stripes are in the model's wear colours),
## a thick neck under a black mane, a round head with big dark eyes and horns swept back, and four thick
## legs on cloven hooves.
func _build_grazer(size: float, hide: Material, under: Material, eye: Material, limbs: Dictionary) -> void:
	var mane := _shell(Color(0.1, 0.09, 0.08), 0.9)
	var horn := _shell(Color(0.68, 0.64, 0.58), 0.45)
	_part("grazer_body", {"Shell": hide, "Mane": mane}, Vector3.ZERO, size)
	var head := {"Shell": _flash, "Mane": mane, "Horn": horn, "Under": under, "Eye": eye}
	_head = _part("grazer_head", head, Vector3(0, 1.34, 0.58) * size, size)
	var legs := {"Shell": limbs.Shell, "Hoof": _shell(Color(0.4, 0.37, 0.34), 0.55)}
	for side: float in [-1.0, 1.0]:
		for z: float in [0.32, -0.4]:
			var hip := Node3D.new()
			hip.position = Vector3(side * 0.19, 0.62, z) * size
			_body_pivot.add_child(hip)
			var knee := Vector3(0, -0.27, 0.0) * size
			_limb(hip, Vector3.ZERO, knee, 0.12 * size, "grazer_leg_upper", legs)
			_legs.append(hip)
			_knees.append(_knee(hip, knee, Vector3(0, -0.62, 0) * size, 0.12 * size, "grazer_leg_lower", legs))
			_foot_rest.append(hip.position + Vector3(0, -0.62, 0) * size)
			_foot_out.append(0.0)


## A boss's presence: light in its colour cast on the ground around it, and motes rising off its back.
## The ground a strike covers, as a flat glowing fan in front: hidden until a wind-up.
func _strike_area() -> MeshInstance3D:
	var radius := float(def.reach) * Creatures.STRIKE_REACH
	var half := acos(Creatures.STRIKE_CONE)
	var points := PackedVector3Array()
	const STEPS := 24
	for i in STEPS:
		var a0 := -half + 2.0 * half * i / STEPS
		var a1 := -half + 2.0 * half * (i + 1) / STEPS
		points.append_array([Vector3.ZERO, Vector3(sin(a1), 0, cos(a1)) * radius, Vector3(sin(a0), 0, cos(a0)) * radius])
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.25, 0.1, 0.0)
	var marker := MeshInstance3D.new()
	marker.mesh = mesh
	marker.material_override = m
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.visible = false
	return marker


func _aura(size: float, color: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 5.0 * size
	light.position = Vector3(0, 0.6 * size, 0)
	add_child(light)
	var motes := CPUParticles3D.new()
	motes.amount = 40
	motes.lifetime = 2.5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.6 * size
	motes.position = Vector3(0, 0.7 * size, 0)
	motes.direction = Vector3.UP
	motes.spread = 30.0
	motes.initial_velocity_min = 0.4
	motes.initial_velocity_max = 1.2
	motes.gravity = Vector3(0, 0.3, 0)
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.9))
	fade.set_color(1, Color(color, 0.0))
	motes.color_ramp = fade
	var dot := SphereMesh.new()
	dot.radius = 0.04 * size
	dot.height = 0.08 * size
	dot.radial_segments = 6
	dot.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	dot.material = m
	motes.mesh = dot
	add_child(motes)


## A knee joint at `knee` on `hip`, with the lower leg down to `foot` hanging from it.
func _knee(hip: Node3D, knee: Vector3, foot: Vector3, radius: float, mesh: String, paint: Dictionary) -> Node3D:
	var joint := Node3D.new()
	joint.position = knee
	hip.add_child(joint)
	_limb(joint, Vector3.ZERO, foot - knee, radius, mesh, paint)
	return joint


## A limb part (modelled up its y from 0 to 1, base radius 1) stretched between two points. Its x points
## out of the bend of a leg, mirrored on the left side so each left leg is its right one's mirror image.
func _limb(parent: Node3D, from: Vector3, to: Vector3, radius: float, mesh: String, paint: Dictionary) -> void:
	var dir := to - from
	var mi := _dressed(mesh, paint)
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var mirror := -1.0 if dir.x < 0.0 else 1.0
	mi.basis = Basis(side * radius * mirror, dir, side.cross(up) * radius)
	mi.position = from
	parent.add_child(mi)


func _shell(color: Color, roughness: float, metal := 0.1) -> ShaderMaterial:
	return Surface.material(_pattern(), color, roughness, metal)


## Grazers are furred; the bugs wear the plates modelled on them.
func _pattern() -> Surface.Pattern:
	return Surface.Pattern.HIDE if kind == "grazer" else Surface.Pattern.PLATE


## Crawlers are the short bugs: everything but grazers, stalkers, flyers and bosses.
func _is_crawler() -> bool:
	return Creatures.shape(kind) == "crawler"


const TONES := {"crawler": Color(0.58, 0.5, 0.43), "stalker": Color(0.36, 0.44, 0.52), "night_crawler": Color(0.16, 0.14, 0.2), "queen": Color(0.46, 0.12, 0.17), "grazer": Color(0.8, 0.69, 0.55), "ember_crawler": Color(0.55, 0.2, 0.1), "magma_stalker": Color(0.3, 0.12, 0.08), "ember_titan": Color(0.13, 0.12, 0.12), "ice_crawler": Color(0.7, 0.8, 0.9), "frost_stalker": Color(0.45, 0.55, 0.7), "rime_wyrm": Color(0.78, 0.88, 0.95), "bloat_crawler": Color(0.5, 0.35, 0.55), "vine_stalker": Color(0.25, 0.4, 0.3), "bloom_mother": Color(0.45, 0.2, 0.5), "shard_crawler": Color(0.4, 0.42, 0.46), "hulk_stalker": Color(0.3, 0.32, 0.36), "hulk_core": Color(0.22, 0.24, 0.27), "canopy_glider": Color(0.42, 0.28, 0.5), "dune_borer": Color(0.66, 0.55, 0.36), "rag_scuttler": Color(0.4, 0.36, 0.3), "slag_spitter": Color(0.32, 0.14, 0.09), "cinder_hound": Color(0.24, 0.12, 0.1), "rime_howler": Color(0.62, 0.7, 0.8), "frost_borer": Color(0.55, 0.68, 0.8), "spore_spitter": Color(0.36, 0.42, 0.28), "hulk_sentry": Color(0.28, 0.3, 0.34), "dust_kite": Color(0.6, 0.5, 0.36), "grit_spitter": Color(0.55, 0.48, 0.36), "ash_kite": Color(0.2, 0.12, 0.1), "snow_lurker": Color(0.75, 0.82, 0.9), "thorn_hound": Color(0.26, 0.38, 0.22), "drift_borer": Color(0.34, 0.36, 0.42)}
const EYES := {"crawler": Color(1.0, 0.55, 0.1), "stalker": Color(1.0, 0.62, 0.15), "night_crawler": Color(0.6, 0.3, 1.0), "ember_crawler": Color(1.0, 0.5, 0.1), "magma_stalker": Color(1.0, 0.4, 0.1), "ember_titan": Color(1.0, 0.45, 0.1), "ice_crawler": Color(0.4, 0.8, 1.0), "frost_stalker": Color(0.4, 0.8, 1.0), "rime_wyrm": Color(0.5, 0.9, 1.0), "queen": Color(1.0, 0.32, 0.16), "grazer": Color(0.02, 0.02, 0.02), "bloat_crawler": Color(0.5, 1.0, 0.6), "vine_stalker": Color(0.9, 1.0, 0.4), "bloom_mother": Color(0.6, 1.0, 0.7), "shard_crawler": Color(0.4, 0.7, 1.0), "hulk_stalker": Color(0.3, 0.65, 1.0), "hulk_core": Color(0.4, 0.8, 1.0), "canopy_glider": Color(0.6, 1.0, 0.75), "dune_borer": Color(1.0, 0.7, 0.2), "rag_scuttler": Color(0.9, 0.85, 0.5), "slag_spitter": Color(1.0, 0.55, 0.1), "cinder_hound": Color(1.0, 0.35, 0.08), "rime_howler": Color(0.55, 0.85, 1.0), "frost_borer": Color(0.45, 0.85, 1.0), "spore_spitter": Color(0.7, 1.0, 0.4), "hulk_sentry": Color(0.3, 0.65, 1.0), "dust_kite": Color(1.0, 0.7, 0.25), "grit_spitter": Color(1.0, 0.75, 0.3), "ash_kite": Color(1.0, 0.45, 0.1), "snow_lurker": Color(0.5, 0.85, 1.0), "thorn_hound": Color(0.8, 1.0, 0.35), "drift_borer": Color(0.4, 0.75, 1.0)}


## The creature parts modelled in Blender (tools/blender/creatures.py and dressing.py), by name, loaded
## once, and where each one's node sits (a dressing part's anchor).
static var _models := {}
static var _anchors := {}


## A body part `mesh` scaled by `size` at `at` on the body.
func _part(mesh: String, paint: Dictionary, at: Vector3, size: float) -> MeshInstance3D:
	var m := _dressed(mesh, paint)
	m.position = at
	m.scale = Vector3.ONE * size
	_body_pivot.add_child(m)
	return m


## An instance of part `mesh`, each material slot painted from `paint` (slot name -> material).
func _dressed(mesh: String, paint: Dictionary) -> MeshInstance3D:
	if _models.is_empty():
		for file: PackedScene in [preload("res://art/creatures.glb"), preload("res://art/dressing.glb")]:
			var scene := file.instantiate()
			for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_models[String(mi.name)] = mi.mesh
				_anchors[String(mi.name)] = mi.position
			scene.free()
	assert(_models.has(mesh), "creatures.glb has no part %s (has %s)" % [mesh, _models.keys()])
	var m := MeshInstance3D.new()
	m.mesh = _models[mesh]
	for i in m.mesh.get_surface_count():
		var slot := m.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, mesh])
		m.set_surface_override_material(i, paint[slot])
	return m


func _physics_process(delta: float) -> void:
	_state_time += delta
	if state == State.WINDUP:
		_show_windup()
	if puppet:
		if state == State.DEAD:
			_die_pose(delta)
		else:
			_animate(delta, _puppet_speed)
		return
	if held and state != State.DEAD:
		# A boss's special (game/creatures/boss_brain.gd) moves it now; its own brain waits.
		_animate(delta, held_speed)
		return
	_stagger = maxf(0.0, _stagger - delta * 8.0)
	if def.get("flies", false):
		_fly(delta)
		return
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	var move := Vector3.ZERO
	# Where it looks, when not where it goes.
	var face := Vector3.ZERO
	match state:
		State.WANDER:
			var pack: Node3D = _scent_cache() if def.get("thief", false) and carried.is_empty() else null
			if def.get("thief", false) and dist < float(def.sight) * sight_scale:
				# Skittish: it bolts from whoever comes near.
				_enter(State.CHASE)
			elif dist < float(def.sight) * sight_scale and not def.get("passive", false):
				_enter(State.BURROW if Creatures.burrows(kind, dist, randf(), not is_nan(floor_y)) else State.CHASE)
				if def.get("pack", false) and band != null:
					# One sees you and the whole pack is up.
					band.scatter(self)
			elif pack != null:
				# A dropped pack on the wind: it makes for it, takes what it can carry and runs.
				var to_pack := pack.global_position - global_position
				to_pack.y = 0.0
				if to_pack.length() < Creatures.THIEF_GRAB:
					stole.emit(self, pack)
					_enter(State.CHASE)
				else:
					move = to_pack.normalized() * float(def.speed) * 0.8
			elif _idle_left > 0.0:
				_idle_left -= delta
			elif position.distance_to(_wander_to) < 1.0 or _state_time > 8.0:
				# Arrived: it stops to sniff and groom a while before wandering on.
				_idle_left = randf_range(1.5, 4.0)
				_wander_to = position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
				_state_time = 0.0
			else:
				move = (_wander_to - position).normalized() * Creatures.wander_speed(kind)
		State.CHASE:
			if def.get("passive", false):
				# Grazers don't fight: struck, they bolt away from you for a while.
				move = -to_target / maxf(dist, 0.01) * float(def.speed)
				if _state_time > 6.0:
					_enter(State.WANDER)
			elif dist > float(def.sight) * sight_scale * 1.8:
				_enter(State.WANDER)
			elif band != null and not band.may_dart(self):
				# Waiting its turn, it circles at a distance, facing in.
				move = Creatures.circle_move(position, target.global_position, Creatures.CIRCLE_RADIUS * float(def.size), _spin) * float(def.speed) * 0.55
				face = to_target
			elif dist < float(def.reach) or Creatures.spit_reaches(def, dist):
				_enter(State.WINDUP)
				telegraphed.emit(self)
			else:
				move = to_target / dist * float(def.speed) * (Creatures.LIMP_SPEED if Creatures.limping(hp, max_hp) else 1.0)
		State.WINDUP:
			_face(to_target, delta * 6.0)
			if _state_time >= float(def.windup):
				_flash.set_shader_parameter("glow", 0.0)
				# A spitter's glob is thrown as it enters its recovery (see _enter) and lands on its own.
				if not def.has("spit") and Creatures.strike_lands(def, to_target, global_basis.z):
					struck.emit(self, float(def.damage))
				# A parried strike has stunned it already (v14 PT10: recovering here undid the stun).
				if state == State.WINDUP:
					_enter(State.RECOVER)
		State.RECOVER:
			if def.has("spit") and dist < float(def.spit.range) * Creatures.SPIT_NEAR:
				# Too close for its liking: it backs off to throw again.
				move = -to_target / maxf(dist, 0.01) * float(def.speed) * 0.7
				face = to_target
			if _state_time >= float(def.cooldown):
				# A borer goes back under to come up somewhere else.
				_enter(State.BURROW if Creatures.dives(def, not is_nan(floor_y)) else State.CHASE)
		State.STAGGER:
			if _state_time >= _stagger_time:
				_enter(State.CHASE)
		State.BURROW when def.get("lurk", false):
			# Lying in wait: still, until prey comes close.
			if dist < Creatures.LURK_REACH:
				_enter(State.EMERGE)
		State.BURROW when def.get("burrower", false) and _state_time < Creatures.BORER_UNDER:
			# Just dived: it swings off round its prey under the ground before it comes in again.
			move = Creatures.circle_move(position, target.global_position, maxf(dist, 7.0), _spin) * float(def.speed)
		State.BURROW:
			# Tunnelling straight at you under the surface, its dust trail the only sign.
			move = to_target / maxf(dist, 0.01) * float(def.speed) * 1.1
			if Creatures.surfaces(def, dist) or _state_time > Creatures.BURROW_LIMIT:
				_enter(State.EMERGE)
				move = Vector3.ZERO
		State.EMERGE:
			# It heaves up out of the ground in a cloud of dust, then rears to strike.
			_face(to_target, delta * 6.0)
			if _state_time >= Creatures.EMERGE_TIME:
				if band != null and not band.may_dart(self):
					# Up beside a packmate already going in: it joins the circle instead.
					_enter(State.CHASE)
				else:
					_enter(State.WINDUP)
					telegraphed.emit(self)
		State.DEAD:
			_die_pose(delta)
			if _state_time > Creatures.CORPSE_SECONDS:
				queue_free()
			return
	if face != Vector3.ZERO:
		_face(face, delta * 6.0)
	elif move.length() > 0.01:
		_face(move, delta * 8.0)
	velocity = Vector3(move.x, 0, move.z) + _knock
	_knock = _knock.move_toward(Vector3.ZERO, delta * 30.0)
	move_and_slide()
	position.y = ground_at(position.x, position.z)
	_animate(delta, move.length())


var _stagger_time := 1.2


## A flyer's brain: it glides high over the ground, circles prey it sees for a while, dives at it through
## its wind-up to strike as it arrives, and climbs back up. Knocked out of a dive it flounders low a moment,
## the opening for a blade. Dead, it falls out of the sky.
func _fly(delta: float) -> void:
	var ground := gen.height(position.x, position.z)
	var to_target := target.global_position - global_position
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var dist := flat.length()
	var move := Vector3.ZERO
	var want := ground + Creatures.GLIDE_HEIGHT
	match state:
		State.WANDER:
			if dist < float(def.sight) * sight_scale:
				_enter(State.CHASE)
			else:
				if Vector2(_wander_to.x - position.x, _wander_to.z - position.z).length() < 2.0 or _state_time > 10.0:
					_wander_to = position + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
					_state_time = 0.0
				move = Vector3(_wander_to.x - position.x, 0.0, _wander_to.z - position.z).normalized() * float(def.speed) * 0.6
		State.CHASE:
			move = Creatures.circle_move(position, target.global_position, Creatures.GLIDE_RADIUS, _spin) * float(def.speed)
			if dist > float(def.sight) * sight_scale * 1.8:
				_enter(State.WANDER)
			elif _state_time > Creatures.GLIDE_CIRCLE and (band == null or band.may_dart(self)):
				_dive_from = position.y
				_enter(State.WINDUP)
				telegraphed.emit(self)
		State.WINDUP:
			# Straight at its prey, timed to arrive as the wind-up ends: step aside late and it misses.
			move = (flat / maxf(float(def.windup) - _state_time, 0.15)).limit_length(float(def.speed) * 3.0)
			want = lerpf(_dive_from, target.global_position.y + 1.0, Creatures.dive_share(_state_time, float(def.windup)))
			if _state_time >= float(def.windup):
				_flash.set_shader_parameter("glow", 0.0)
				if Creatures.strike_lands(def, flat, global_basis.z) and absf(to_target.y) < 2.5:
					struck.emit(self, float(def.damage))
				_dive_from = position.y
				# Parried, it is already floundering low (v14 PT10: climbing away here undid the stun).
				if state == State.WINDUP:
					_enter(State.RECOVER)
		State.RECOVER:
			# Up and away past its prey, then round again.
			move = global_basis.z * float(def.speed)
			want = lerpf(_dive_from, want, Creatures.climb_share(_state_time))
			if _state_time >= maxf(float(def.cooldown), Creatures.CLIMB_SECONDS):
				_enter(State.CHASE)
		State.STAGGER:
			# Floundering low, wings beating, until it rights itself and climbs.
			want = maxf(position.y - delta * 2.0, ground + 1.2)
			if _state_time >= _stagger_time:
				_dive_from = position.y
				_enter(State.RECOVER)
		State.DEAD:
			_die_pose(delta)
			position.y = maxf(ground, position.y - delta * minf(_state_time * 9.8, 20.0))
			if _state_time > Creatures.CORPSE_SECONDS:
				queue_free()
			return
		_:
			_enter(State.CHASE)
	if move.length() > 0.01:
		_face(move, delta * 4.0)
	velocity = Vector3(move.x, 0.0, move.z) + _knock
	_knock = _knock.move_toward(Vector3.ZERO, delta * 30.0)
	move_and_slide()
	position.y = maxf(move_toward(position.y, want, delta * (40.0 if state == State.WINDUP else 4.0)), ground + 0.5)
	_animate(delta, move.length())


## A glob's arc is tested against the base in this many straight chords.
const GLOB_CHORDS := 8


## A flyer high over the ground, out of a blade's reach.
## A spitter throws: a glob of its blood from its mouth, in an arc to where its prey stands now. It lands
## after its flight (Creatures.glob_time); only the host's spitter hurts with it, guests' copies show it.
func _spit() -> void:
	if not is_inside_tree() or target == null or not is_instance_valid(target):
		return
	var size := float(def.size)
	var from := global_position + Vector3.UP * 0.7 * size + global_basis.z * 0.6 * size
	var to := target.global_position + Vector3.UP * 0.3
	var glob := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.16 * size
	ball.height = 0.32 * size
	glob.mesh = ball
	glob.material_override = _glow(def.blood, 2.5)
	glob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(glob)
	glob.global_position = from
	# v14 PT15: the arc meets the base: a glob that strikes a wall or a roof on its way splashes there,
	# harmless. It flew through them, onto a pilot sheltering in a sealed room on Cinder and Verdance.
	var end := 1.0
	var space := get_world_3d().direct_space_state
	var past: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		past.append((target as CollisionObject3D).get_rid())
	for i in GLOB_CHORDS:
		var q := PhysicsRayQueryParameters3D.create(Creatures.glob_at(from, to, float(i) / GLOB_CHORDS), Creatures.glob_at(from, to, float(i + 1) / GLOB_CHORDS))
		q.exclude = past
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.collider as Node).get_parent() is Base:
			end = (i + Creatures.glob_at(from, to, float(i) / GLOB_CHORDS).distance_to(hit.position) / maxf(q.from.distance_to(q.to), 0.001)) / GLOB_CHORDS
			break
	var tween := glob.create_tween()
	tween.tween_method(func(t: float) -> void: glob.global_position = Creatures.glob_at(from, to, t), 0.0, end, Creatures.glob_time(def, from, to) * end)
	tween.tween_callback(Creature._glob_landed.bind(weakref(self), glob, Creatures.glob_at(from, to, end), def.blood as Color, end >= 1.0))
	_sound("spit", from)


## A glob lands at `at`: it splashes, and hurts the spitter's prey if it still stands within the splash
## (`open`: not stopped by a wall or roof on its way). Static and by weak reference: the spitter may be gone.
static func _glob_landed(spitter: WeakRef, glob: MeshInstance3D, at: Vector3, color: Color, open: bool) -> void:
	if is_instance_valid(glob):
		Effects.burst(glob.get_parent(), at, color, 14)
		glob.queue_free()
	var c := spitter.get_ref() as Creature
	if c != null:
		c._sound("splat", at)
	if not open or c == null or c.puppet or c.target == null or not is_instance_valid(c.target):
		return
	if Creatures.glob_hits(c.def, at, c.target.global_position):
		c.struck.emit(c, float(c.def.damage))


## The nearest dropped pack a thief can smell, or null.
func _scent_cache() -> Node3D:
	var best: Node3D = null
	var near := Creatures.THIEF_SCENT
	for pack: Node3D in get_tree().get_nodes_in_group("caches"):
		var d := pack.global_position.distance_to(global_position)
		if d < near:
			best = pack
			near = d
	return best


func aloft() -> bool:
	return def.get("flies", false) and global_position.y - gen.height(global_position.x, global_position.z) > Creatures.ALOFT


## A flyer's wings: a few slow beats now and then as it glides, a flurry climbing or floundering, swept
## back for a dive; the body banks into its turns and pitches down to dive, and the tail whips behind.
func _glide_pose(delta: float) -> void:
	_phase += delta
	var beat := 0.08 + 0.45 * sin(_phase * 5.0) * maxf(0.0, sin(_phase * 0.7))
	var swept := 0.0
	var pitch := 0.0
	if state == State.WINDUP:
		var t := _state_time / float(def.windup)
		swept = 0.9 * ease(t, 0.5)
		beat = -0.2
		pitch = 0.15 + 0.5 * Creatures.dive_share(_state_time, float(def.windup))
	elif state == State.RECOVER or state == State.STAGGER:
		beat = 0.6 * sin(_phase * 14.0)
		pitch = -0.35 if state == State.RECOVER else 0.2
	var rate := minf(1.0, delta * 20.0)
	for w in _wings:
		var side := signf(w.position.x)
		w.rotation.z = lerpf(w.rotation.z, side * beat, rate)
		w.rotation.y = lerpf(w.rotation.y, side * swept, minf(1.0, delta * 8.0))
	# Turning toward a wing dips it.
	var turn := angle_difference(_last_yaw, rotation.y) / maxf(delta, 0.001)
	_last_yaw = rotation.y
	var bank := clampf(-turn * 0.5, -0.6, 0.6)
	_body_pivot.rotation = _body_pivot.rotation.lerp(Vector3(pitch, 0.0, bank), minf(1.0, delta * 4.0))
	_body_pivot.position.y = 0.15 * float(def.size) * sin(_phase * 1.3)
	_tail.rotation.y = 0.3 * sin(_phase * 3.0)
	_flinch = maxf(0.0, _flinch - delta * 4.0)
	_body_pivot.scale = _breathing(delta)


func _enter(next: State) -> void:
	if band != null and state in [State.RECOVER, State.STAGGER] and next != state:
		band.done(self)
	var was := state
	state = next
	if next == State.RECOVER and was == State.WINDUP and def.has("spit"):
		_spit()
	if next == State.RECOVER and was == State.WINDUP:
		# The strike: the body stretches out along the blow, and snaps back.
		_stretch = 1.0
	_state_time = 0.0
	if next != State.DEAD:
		# Under the ground nothing can strike it, nor see it.
		collision_layer = 0 if next == State.BURROW else LAYER
	if next == State.CHASE:
		_spin = 1.0 if randf() < 0.5 else -1.0
	elif next == State.EMERGE:
		surfacing.emit(self)
	elif next == State.BURROW and was != State.BURROW:
		_sound("dive", global_position if is_inside_tree() else position)
	if next != State.WINDUP:
		_flash.set_shader_parameter("glow", 0.0)
		_eye.emission_energy_multiplier = 2.5
		if _strike_marker != null:
			_strike_marker.visible = false


## Through a wind-up the head glows, the eyes flare, and a boss's strike area brightens on the ground.
## Guests' copies show it too, from the state the host sends.
func _show_windup() -> void:
	var ready := minf(1.0, _state_time / float(def.windup))
	_flash.set_shader_parameter("glow", ready * 3.0)
	_eye.emission_energy_multiplier = 2.5 + ready * 10.0
	if _strike_marker != null:
		_strike_marker.visible = true
		_strike_marker.position.y = 0.06
		(_strike_marker.material_override as StandardMaterial3D).albedo_color.a = 0.15 + 0.5 * ready


func _face(dir: Vector3, rate: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, rate))


## Legs step in alternating tripods; the body bobs, and rears up through a wind-up.
## v12 T2: far from the camera, a creature's pose (legs, breath, head) is worked out a third as often,
## the time between carried over so its gait keeps its pace. Its brain and movement still run every step.
const POSE_NEAR := 60.0
var _pose_skip := 0
var _pose_saved := 0.0
var _pose_far := false
var _pose_check := 0.0


func _animate(delta: float, speed: float) -> void:
	_pose_check -= delta
	if _pose_check <= 0.0:
		_pose_check = 0.5
		var cam := get_viewport().get_camera_3d()
		_pose_far = cam != null and cam.global_position.distance_squared_to(global_position) > POSE_NEAR * POSE_NEAR \
			and boss_brain_free()
	if _pose_far and state != State.WINDUP and state != State.DEAD:
		_pose_saved += delta
		_pose_skip = (_pose_skip + 1) % 3
		if _pose_skip != 0:
			return
		delta = _pose_saved
	_pose_saved = 0.0
	_animate_now(delta, speed)


## Whether no boss fight holds this creature (bosses always pose at full rate).
func boss_brain_free() -> bool:
	return not held and not def.get("boss", false)


func _animate_now(delta: float, speed: float) -> void:
	if def.get("flies", false):
		_glide_pose(delta)
		return
	var size := float(def.size)
	# Big creatures step slower.
	_phase += delta * (2.0 + speed * 2.2) / maxf(1.0, sqrt(size))
	var stride := minf(1.0, speed / 3.0)
	var limp := Creatures.limping(hp, max_hp)
	for i in _legs.size():
		# Alternate tripods: legs 0, 3, 4 with each other, 1, 2, 5 the other half-step.
		var group := 0.0 if (i % 2 == 0) == ((i / 2) % 2 == 0) else PI
		var swing := sin(_phase * TAU * 0.5 + group)
		if limp and i == 1:
			# Badly hurt: one leg dragged, barely lifted.
			swing *= 0.3
		var side := 1.0 if _legs[i].position.x > 0.0 else -1.0
		# Forward and back about the hip, and lifted (knee up) while swinging forward.
		_legs[i].rotation = Vector3(-maxf(0.0, swing) * 0.35 * stride, swing * 0.4 * stride, side * maxf(0.0, swing) * 0.25 * stride)
		# The knee folds while the foot is in the air, and straightens as it plants.
		var lift := maxf(0.0, swing) * stride
		if kind == "grazer":
			_knees[i].rotation.x = lift * 0.9
		else:
			_knees[i].rotation.z = side * lift * 0.7
	_body_pivot.rotation.z = sin(_phase * TAU * 0.5) * 0.04 * stride
	if limp:
		# It lurches onto the good side each step.
		_body_pivot.rotation.z += absf(sin(_phase * PI)) * 0.08 * stride
	if not _legs.is_empty():
		_plant_feet(delta)
	# At a run the body bounds: hunters (pack kinds, hounds) gallop, the rest scuttle with a smaller hop.
	var run := clampf((speed - 3.0) / 4.0, 0.0, 1.0)
	var bound := (0.12 if def.get("pack", false) else 0.06) * run * size
	_body_pivot.position.y = absf(sin(_phase * PI)) * (0.04 * minf(1.0, speed) + bound) + _sink
	_tunnel(delta)
	var idle := state == State.WANDER and speed < 0.1 and _segments.is_empty()
	if idle and _is_crawler() and sin(_state_time * 0.8) > 0.2:
		# Grooming: the front pair raised and rubbing at the head, in turn.
		for i in 2:
			_legs[i].rotation.x -= 0.55 + 0.25 * sin(_state_time * 9.0 + PI * i)
	if not _segments.is_empty():
		# A legless body rears and strikes with its front, not its whole length.
		_slither(delta, speed)
	else:
		var rear := 0.0
		if idle:
			# Sniffing the ground, or a grazer cropping it: the head dips and bobs.
			rear = 0.32 + 0.05 * sin(_state_time * 2.0) if kind == "grazer" else 0.1 + 0.07 * maxf(0.0, sin(_state_time * 5.0))
		elif state == State.WINDUP:
			# Rearing up to throw itself: crawlers rear high, as a pounce.
			rear = (-0.65 if _is_crawler() else -0.5) * ease(_state_time / float(def.windup), 0.6)
		elif state == State.RECOVER and _state_time < 0.25:
			rear = 0.45
		elif state == State.CHASE:
			# Running, it leans into the chase, head low.
			rear = 0.12 * run
		if state == State.WINDUP and def.get("boss", false):
			# A boss rears higher and longer: its strike is read from across the arena.
			rear *= 1.35
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, rear, minf(1.0, delta * 12.0))
		# It draws back through the wind-up and throws its weight forward with the strike.
		var reach := 0.0
		if state == State.WINDUP:
			reach = -0.28 * size * ease(_state_time / float(def.windup), 0.5)
		elif state == State.RECOVER:
			reach = Creatures.lunge(_state_time) * size
		_body_pivot.position.z = lerpf(_body_pivot.position.z, reach, minf(1.0, delta * 18.0))
	# Scythes rise and fold back through the wind-up, and slash down and out with the strike.
	var lift := 0.0
	var fold := 0.0
	if state == State.WINDUP:
		var t := ease(_state_time / float(def.windup), 0.5)
		lift = -0.7 * t
		fold = 0.4 * t
	elif state == State.RECOVER and _state_time < 0.35:
		var s := sin(_state_time / 0.35 * PI)
		lift = 1.3 * s
		fold = -1.1 * s
	for i in _arms.size():
		var side := signf(_arms[i].position.x)
		_arms[i].rotation = _arms[i].rotation.lerp(_arm_rest * Vector3(1.0, side, side) + Vector3(lift, 0.0, 0.0), minf(1.0, delta * 14.0))
		_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x, _elbow_rest + fold, minf(1.0, delta * 14.0))
	_flinch = maxf(0.0, _flinch - delta * 4.0)
	var f := _flinch * _flinch
	var r := Creatures.recoil(_hit_from, _hit_power * f)
	var tip := Vector3(r.x, 0.0, r.y)
	var shift := Vector3(-_hit_from.x, 0.0, -_hit_from.y) * r.z * size
	if state == State.STAGGER:
		# Dazed: swaying on splayed legs, head hanging, sunk low: the opening to punish shows.
		tip += Vector3(0.2 + 0.08 * sin(_state_time * 3.1), 0.0, 0.22 * sin(_state_time * 4.2))
		shift.y = -0.1 * size
		for i in _legs.size():
			_legs[i].rotation.z += signf(_legs[i].position.x) * 0.25
	_recoil.rotation = _recoil.rotation.lerp(tip, minf(1.0, delta * 25.0))
	_recoil.position = _recoil.position.lerp(shift, minf(1.0, delta * 25.0))
	if kind != "grazer":
		# The struck side's legs buckle for an instant.
		for i in _knees.size():
			if signf(_legs[i].position.x) == signf(_hit_from.x):
				_knees[i].rotation.z += signf(_legs[i].position.x) * 0.5 * f * _hit_power
	_body_pivot.scale = _breathing(delta) * Vector3(1.0 + 0.06 * f, 1.0 - 0.08 * f, 1.0 + 0.04 * f)
	if state == State.WINDUP:
		# The last of a wind-up trembles with the strain: a boss shakes, the rest quiver.
		var strain := clampf((_state_time / float(def.windup) - 0.55) / 0.45, 0.0, 1.0)
		var shake := strain * (0.05 if def.get("boss", false) else 0.015) * size
		_recoil.position += Vector3(sin(_state_time * 71.0), 0.0, sin(_state_time * 53.0 + 1.3)) * shake
	elif state == State.RECOVER and def.get("boss", false) and _state_time < 0.4:
		# A boss's blow lands with its whole weight: it drops onto the ground it struck.
		_recoil.position.y -= 0.14 * size * sin(_state_time / 0.4 * PI)
	_head_look(delta)
	# A bloater's sacs pulse, and swell as it rears to strike; a lurker's fronds sway, streaming as it runs.
	var now := Time.get_ticks_msec() / 1000.0
	for i in _sacs.size():
		var swell := 1.0 + 0.07 * sin(now * 2.6 + i * 2.1)
		if state == State.WINDUP:
			swell += 0.18 * ease(_state_time / float(def.windup), 0.4)
		_sacs[i].scale = Vector3.ONE * size * swell
	if _gullet != null:
		# A spitter's sac swells through its wind-up and empties with the throw.
		var fill := 1.0 + 0.04 * sin(now * 3.0)
		if state == State.WINDUP:
			fill += 0.45 * ease(_state_time / float(def.windup), 0.5)
		elif state == State.RECOVER:
			fill -= 0.25 * maxf(0.0, 1.0 - _state_time * 2.0)
		_gullet.scale = Vector3.ONE * size * fill
	if _auger != null:
		# A borer's auger turns as it goes, and whirls as it comes up and rears to strike.
		_auger.rotation.z += delta * (minf(speed, 6.0) * 2.0 + (18.0 if state in [State.EMERGE, State.WINDUP] else 1.0))
	for i in _fronds.size():
		var side := signf(_fronds[i].position.x)
		_fronds[i].rotation = Vector3(0.1 * sin(now * 1.7 + i) + minf(speed, 5.0) * 0.05, 0.0, side * 0.12 * sin(now * 1.5 + i * 1.3))


## Breathing: a slow swell of the chest at rest, quicker and deeper after a chase or a strike; big bodies
## breathe slower. The strike's stretch rides on it. Returns the body's scale.
func _breathing(delta: float) -> Vector3:
	var size := float(def.size)
	var hard := 1.0 if state in [State.CHASE, State.RECOVER, State.STAGGER] else 0.0
	_breath += delta * (1.6 + 1.6 * hard) / maxf(1.0, sqrt(size))
	var b := sin(_breath) * (0.018 + 0.017 * hard)
	_stretch = maxf(0.0, _stretch - delta * 5.0)
	var s := _stretch * _stretch * 0.14
	return Vector3(1.0 + b * 0.6 - s * 0.4, 1.0 + b - s * 0.5, 1.0 + b * 0.3 + s)


## The head turns to what it hunts: it tracks its prey through a chase and a wind-up, glances round at rest,
## and drops a touch as it rears to strike. Wyrms and flyers turn their whole front instead.
func _head_look(delta: float) -> void:
	if _head == null:
		return
	var want := Vector2.ZERO
	if state in [State.CHASE, State.WINDUP, State.EMERGE, State.RECOVER] and is_instance_valid(target):
		var local := to_local(target.global_position)
		want.x = clampf(atan2(local.x, local.z), -0.7, 0.7)
		want.y = clampf(-atan2(local.y - 0.6 * float(def.size), Vector2(local.x, local.z).length()), -0.35, 0.35)
		if state == State.WINDUP:
			want.y += 0.2 * ease(_state_time / float(def.windup), 0.5)
	elif state == State.WANDER:
		# Looking about: a slow scan, now and then a quick glance.
		var now := Time.get_ticks_msec() / 1000.0 + _breath
		want.x = 0.45 * sin(now * 0.37) + 0.2 * signf(sin(now * 0.11)) * maxf(0.0, sin(now * 1.9))
	_look = _look.lerp(want, minf(1.0, delta * 6.0))
	_head.rotation = Vector3(_look.y, _look.x, 0.0)


## Dead: a crawler flips onto its back, the rest fall on the side away from the killing blow; the legs
## twitch and curl in, it lies there a while, and in the last second and a half sinks out of sight.
func _die_pose(delta: float) -> void:
	var roll := PI * 0.9 if _is_crawler() else PI * 0.5 * (1.0 if _hit_from.x >= 0.0 else -1.0)
	_body_pivot.rotation.z = move_toward(_body_pivot.rotation.z, roll, delta * 5.0)
	_recoil.rotation = _recoil.rotation.lerp(Vector3.ZERO, minf(1.0, delta * 6.0))
	_recoil.position = _recoil.position.lerp(Vector3.ZERO, minf(1.0, delta * 6.0))
	var curl := minf(1.0, _state_time * 1.5)
	var twitch := maxf(0.0, 1.0 - _state_time / 1.6) * 0.3 * sin(_state_time * 31.0)
	for i in _legs.size():
		var side := 1.0 if _legs[i].position.x > 0.0 else -1.0
		var jerk := twitch * (1.0 if i % 2 == 0 else -1.0)
		_legs[i].rotation = _legs[i].rotation.lerp(Vector3(-0.4 + jerk, 0.0, -side * 0.9), curl * delta * 4.0)
		if kind != "grazer":
			_knees[i].rotation.z = lerpf(_knees[i].rotation.z, -side * 1.2 + jerk, curl * delta * 4.0)
	_body_pivot.position.y = -maxf(0.0, _state_time - (Creatures.CORPSE_SECONDS - 1.5)) * 0.8 * float(def.size)
	# The light goes out of it: the eyes dim over a second, and the body slumps as the breath leaves it.
	_eye.emission_energy_multiplier = move_toward(_eye.emission_energy_multiplier, 0.0, delta * 3.0)
	_flash.set_shader_parameter("glow", 0.0)
	var slump := minf(1.0, _state_time * 2.0)
	_body_pivot.scale = _body_pivot.scale.lerp(Vector3(1.04, 0.86, 1.04), slump * minf(1.0, delta * 6.0))
	if _head != null:
		_head.rotation = _head.rotation.lerp(Vector3(0.35, _look.x, 0.0), minf(1.0, delta * 3.0))


## Tunnelling: hidden under the ground with a trail of dust above it, then heaving up out of it in a cloud
## through EMERGE. Runs on guests' copies too, from the state the host sends.
func _tunnel(delta: float) -> void:
	_body_pivot.visible = state != State.BURROW
	if state != State.BURROW and state != State.EMERGE:
		return
	var size := float(def.size)
	if state == State.EMERGE:
		# Most of the way up only at the end, so the dust comes first.
		_body_pivot.position.y -= size * (1.0 - smoothstep(Creatures.EMERGE_TIME - 0.45, Creatures.EMERGE_TIME, _state_time))
	_dust_wait -= delta
	if _dust_wait <= 0.0:
		_dust_wait = 0.08 if state == State.EMERGE else 0.14
		var spread := Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)) * size
		Effects.dust(get_parent(), global_position + spread, dust_color, size * (1.5 if state == State.EMERGE else 0.8))


## Feet on uneven ground: the body leans with the slope under it and sinks until its lowest foot touches,
## and each other foot is raised to its own ground, sprawled legs by rolling at the hip, a grazer's upright
## legs by folding at the knee. Runs after the gait pose, adding to it, so lifted feet stay lifted.
func _plant_feet(delta: float) -> void:
	var size := float(def.size)
	var rate := minf(1.0, delta * 10.0)
	var lean := Creatures.slope_lean(ground_at, global_position, global_basis.z, global_basis.x, size)
	_ground.rotation.x = lerpf(_ground.rotation.x, lean.x, rate)
	_ground.rotation.z = lerpf(_ground.rotation.z, lean.y, rate)
	var gaps: Array[float] = []
	for i in _legs.size():
		var foot := _ground.global_transform * _foot_rest[i]
		gaps.append(ground_at(foot.x, foot.z) - foot.y)
	var sink := clampf(gaps.min(), -Creatures.MAX_SINK * size, 0.0)
	_sink = lerpf(_sink, sink, rate)
	for i in _legs.size():
		_plant[i] = lerpf(_plant[i], clampf(gaps[i] - sink, 0.0, Creatures.MAX_RAISE * size), rate)
		if kind == "grazer":
			var fold := Creatures.knee_fold(0.27 * size, 0.35 * size, 0.62 * size - _plant[i])
			_legs[i].rotation.x -= fold.x
			_knees[i].rotation.x += fold.y
		else:
			_legs[i].rotation.z += asin(clampf(_plant[i] / _foot_out[i], -0.8, 0.8))


## v14 Q1: a puppet walking in place at its wandering pace on a flat floor where it stands (the journal's
## turntable, which has no ground of its own).
func walk_in_place() -> void:
	floor_y = global_position.y
	_puppet_speed = Creatures.wander_speed(kind)


## The ground it stands on at (x, z): a vault guard's floor, else the land's.
func ground_at(x: float, z: float) -> float:
	return gen.height(x, z) if is_nan(floor_y) else floor_y


## A guest's copy follows what the host says this creature is doing.
func follow_host(pos: Vector3, yaw: float, host_state: int, host_hp: float, delta: float) -> void:
	var moved := Vector2(pos.x - position.x, pos.z - position.z).length()
	_puppet_speed = moved / maxf(delta, 0.001)
	position = pos if moved > 8.0 else position.lerp(pos, minf(1.0, delta * 12.0))
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 12.0))
	if host_state != state:
		_enter(host_state as State)
		if state == State.WINDUP:
			telegraphed.emit(self)
		if state == State.DEAD:
			collision_layer = 0
	hp = host_hp


## Bolt away from whoever is near: a grazer struck, or one of its herd.
func bolt() -> void:
	if state != State.DEAD:
		_enter(State.CHASE)


## A blow: damage, and stagger once enough has landed quickly.
## A blow of `damage` from someone standing at `from` (shoves it away from there).
## A blow of `damage` from `from`, blunted by any armour; `stagger_scale` is Combat.HEAVY_STAGGER for a
## heavy swing, 1 otherwise.
func take_hit(damage: float, from: Vector3, stagger_scale: float) -> void:
	if state == State.DEAD or state == State.BURROW:
		return
	var b := VoidCombat.blow(damage, stagger_scale, float(def.get("armor", 0.0)))
	hp -= float(b.damage)
	rock(from, Creatures.recoil_power(float(b.damage), max_hp, stagger_scale))
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		_knock = away.normalized() * VoidCombat.knockback(float(b.damage), float(def.size))
	if hp <= 0.0:
		_enter(State.DEAD)
		collision_layer = 0
		# A flyer's drops land where it falls, on the ground under it.
		var at := global_position
		if def.get("flies", false):
			at.y = gen.height(at.x, at.z)
		died.emit(kind, at)
		return
	_stagger += float(b.stagger)
	if state == State.WANDER:
		_enter(State.CHASE)
		if band != null and def.get("passive", false):
			band.scatter(self)
	if _stagger >= float(def.stagger):
		_stagger = 0.0
		stun(1.2)


## A blow from `from` (world) lands: the body blinks and rocks back away from it at `power` (0 … 1, see
## Creatures.recoil_power). Guests' copies get it too, from their own blows.
func rock(from: Vector3, power: float) -> void:
	_flinch = 1.0
	flash_hit()
	var local := to_local(from)
	if Vector2(local.x, local.z).length() > 0.01:
		_hit_from = Vector2(local.x, local.z).normalized()
	_hit_power = power


## The body blinks white for an instant where a blow lands: an overlay on every part, removed once it has
## faded so it costs nothing between hits.
func flash_hit() -> void:
	if _hit_overlay == null:
		_hit_overlay = StandardMaterial3D.new()
		_hit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hit_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hit_overlay.albedo_color = Color(1, 1, 1, 0)
	var parts := _body_pivot.find_children("*", "MeshInstance3D", true, false)
	for m: MeshInstance3D in parts:
		if m != _strike_marker:
			m.material_overlay = _hit_overlay
	if _hit_tween != null:
		_hit_tween.kill()
	_hit_overlay.albedo_color.a = 0.85
	# The tree's tween, not the body's: it must fade even on a body that isn't processing.
	_hit_tween = get_tree().create_tween()
	_hit_tween.tween_property(_hit_overlay, "albedo_color:a", 0.0, HIT_FLASH_S)
	# Untyped: the body may be freed before the fade ends, and a typed loop would choke on its parts.
	_hit_tween.tween_callback(func() -> void:
		for m: Variant in parts:
			if is_instance_valid(m):
				(m as MeshInstance3D).material_overlay = null)


## Whether the hit flash is showing now.
func flashing() -> bool:
	return _hit_overlay != null and _hit_overlay.albedo_color.a > 0.0


## Knocked off balance: no strikes for a while.
func stun(seconds: float) -> void:
	if state == State.DEAD:
		return
	_stagger_time = seconds
	_enter(State.STAGGER)


## Make kind's sound for `event` at `at`, if it has one.
func _sound(event: String, at: Vector3) -> void:
	var sound := Creatures.event_sound(kind, event)
	if sound != "":
		sounded.emit(sound, at)
