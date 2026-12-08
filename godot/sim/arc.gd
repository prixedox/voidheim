## The whole arc, crash to ending, as the arc bot plays it (checks/arc.gd, v14 P1): for each main goal
## (Goals.LIST) what the bot does to meet it through the game's own actions. The game's goal tracker must
## then move on by itself; the bot never writes the goal. What the bot is handed instead of mining it is
## kept in a ledger, for the balance pass (P2).
class_name Arc
extends RefCounted

## Goal id -> how the bot meets it. "do" names the bot's play for it; "stage" is the terraforming stage a
## goal waits for (slept toward, with the machines it can build); "build" the pieces it puts down.
const PLAN := {
	"ore": {"do": "mine"},
	"fabricator": {"do": "kit", "kit": "fabricator_kit"},
	"ingot": {"do": "smelt"},
	"shelter": {"do": "room"},
	"heater": {"do": "build", "build": ["heater"]},
	"factory": {"do": "line"},
	"power": {"do": "build", "build": ["solar_panel", "solar_panel", "battery"]},
	"blue_sky": {"do": "terraform", "stage": "blue_sky"},
	"boss": {"do": "boss", "boss": "queen"},
	"ship": {"do": "ship"},
	"travel": {"do": "travel", "to": "cinder"},
	"cargo": {"do": "cargo"},
	"grass": {"do": "terraform", "stage": "grass"},
	"breathable": {"do": "terraform", "stage": "breathable"},
	"records": {"do": "records"},
	"beacon": {"do": "beacon"},
}

## The machines a terraforming goal builds more of each night it waits, as they open.
const TERRAFORMERS := ["heater", "vent", "algae_generator", "vegetube"]
## How many of each it adds per night, and the most nights it waits for one stage.
const PER_NIGHT := 2
const MOST_NIGHTS := 120


## The plan for goal `id` (an empty one for an unknown goal).
static func plan(id: String) -> Dictionary:
	return PLAN.get(id, {})


## The worlds the bot visits for the Beacon's drawings, in the order it flies them: each world with a
## Holder record, home last.
static func record_worlds() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in HolderLogs.RECORDS:
		var body: String = HolderLogs.RECORDS[id][0]
		if body != "outhold" and not out.has(body):
			out.append(body)
	out.append("outhold")
	return out


## `ledger` with `items` added (what the bot was handed rather than mining or making).
static func handed(ledger: Dictionary, items: Dictionary) -> Dictionary:
	return Inventory.merge(ledger, items)
