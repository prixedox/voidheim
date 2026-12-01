## The Holders' Beacon, the megaproject (Satisfactory's space elevator in spirit): built on Outhold from
## the drawings in the vaults, phase by phase, each taking large counts of top-tier parts handed in at it
## (as at the Milestone Terminal: Milestones.remaining/takes/deliver with PHASES). Lighting the last phase
## is the ending. Progress is the game's, like the milestones. Pure.
class_name Beacon
extends RefCounted

## In order: {name, cost {item: n}, part (the model part it shows once paid, in art/beacon.glb)}.
## Counts are first guesses: a factory at Deep Mining makes each phase in an hour or two. v11 A2: the
## pacing model (docs/pacing.md) made the first two in 6 minutes each and the core in 23, so they were
## raised (footing and mast four times, core twice) to about half an hour to an hour each. v11 J8 added
## the late-game chain's parts (only added, so a save part-way through a phase still loads): the mast
## carries radio units, the core quantum chips, the ignition Holder cores, antimatter and plasma lenses.
## After J10 each phase gains the late parts the same way: ballistic plates in the footing, insulated
## cable and servos up the mast, sensors and AI cores in the core, capacitors and plasma nozzles to light it.
## v11 Length adds the packager's goods the same way: hull casings in the footing, boards and plastic up the
## mast, control units in the core and the ignition.
const PHASES := [
	{"name": "Footing", "cost": {"steel": 3600, "frame": 960, "titanium_alloy": 480, "cobalt_steel": 180, "ballistic_plate": 90, "hull_casing": 120}, "part": "beacon_footing"},
	{"name": "Lattice Mast", "cost": {"titanium_alloy": 1920, "rod": 4800, "motor": 480, "glass": 1440, "radio_module": 60, "composite_plate": 120, "insulated_cable": 600, "servo": 60, "board": 600, "plastic": 900}, "part": "beacon_lattice"},
	{"name": "Core", "cost": {"supercomputer": 180, "heat_sink": 720, "computer": 360, "iridium_ingot": 240, "quantum_chip": 8, "cooling_system": 60, "turbo_motor": 30, "sensor": 90, "ai_core": 18, "control_unit": 120}, "part": "beacon_core"},
	{"name": "Ignition", "cost": {"fusion_cell": 180, "iridium_ingot": 240, "nickel_ingot": 360, "supercomputer": 60, "holder_core": 4, "antimatter_cell": 10, "plasma_lens": 6, "capacitor": 90, "plasma_nozzle": 30, "control_unit": 60}, "part": "beacon_crown"},
]
## The model part shown from the moment it is placed.
const SITE := "beacon_site"
## The goal whose finding opens the Beacon to build: its drawings, every vault record.
const OPENED_BY := "records"


## Whether the Beacon is lit: every phase paid.
static func lit(done: int) -> bool:
	return done >= PHASES.size()


## The model parts shown with `done` phases paid: the site, then each paid phase's part.
static func parts(done: int) -> Array[String]:
	var out: Array[String] = [SITE]
	for i in mini(done, PHASES.size()):
		out.append(PHASES[i].part)
	return out
