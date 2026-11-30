## The Holders' Beacon, the megaproject (Satisfactory's space elevator in spirit): built on Outhold from
## the drawings in the vaults, phase by phase, each taking large counts of top-tier parts handed in at it
## (as at the Milestone Terminal: Milestones.remaining/takes/deliver with PHASES). Lighting the last phase
## is the ending. Progress is the game's, like the milestones. Pure.
class_name Beacon
extends RefCounted

## In order: {name, cost {item: n}, part (the model part it shows once paid, in art/beacon.glb)}.
## Counts are first guesses: a factory at Deep Mining makes each phase in an hour or two. v11 J8 added the
## late-game chain's parts (only added, so a save part-way through a phase still loads): the mast carries
## radio units, the core quantum chips, the ignition Holder cores, antimatter and plasma lenses.
const PHASES := [
	{"name": "Footing", "cost": {"steel": 300, "frame": 80, "titanium_alloy": 40, "cobalt_steel": 60}, "part": "beacon_footing"},
	{"name": "Lattice Mast", "cost": {"titanium_alloy": 160, "rod": 400, "motor": 40, "glass": 120, "radio_module": 20, "composite_plate": 40}, "part": "beacon_lattice"},
	{"name": "Core", "cost": {"supercomputer": 30, "heat_sink": 120, "computer": 60, "iridium_ingot": 40, "quantum_chip": 8, "cooling_system": 20, "turbo_motor": 10}, "part": "beacon_core"},
	{"name": "Ignition", "cost": {"fusion_cell": 60, "iridium_ingot": 80, "nickel_ingot": 120, "supercomputer": 20, "holder_core": 4, "antimatter_cell": 10, "plasma_lens": 6}, "part": "beacon_crown"},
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
