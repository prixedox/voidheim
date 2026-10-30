## The Signal: logs of the Holders, the expedition that came before you. Each wreck holds one; read in
## order, they tell how the Holders came, built, terraformed and failed. Our own story. Pure data.
class_name HolderLogs
extends RefCounted

## id -> [world, title, text]
const LOGS := {
	"h01": ["outhold", "Landfall", "Day one on Outhold. The pods came down scattered; Ilse's is cracked open and the air in it is gone. We have iron, ice and a lot of rock. Vey says a moon this dead is a clean slate. I say it is a grave that hasn't been dug yet."],
	"h02": ["outhold", "The Queen", "Something in the canyons answers when we leave the dead crawlers' husks on the old stones. Big. We lost the cargo walker to it. Whatever it guards, the plasma cutters won't work without what's inside it."],
	"h03": ["outhold", "Blue", "The heaters ran for forty days and this morning the sky was blue. Not grey, not ochre. Blue. Nobody said anything for a long time."],
	"h04": ["cinder", "Furnace", "Cinder burns the soles of the boots through. The uranium is everywhere in the canyons, and so are the things that live on the heat. We built the first reactor rods here and sent them home on rockets."],
	"h05": ["cinder", "The Titan", "It rose out of the dunes when we disturbed the altar. Three ships' crews against one creature. We won, mostly. The heart it carried still glows on the bench."],
	"h06": ["cinder", "Supply Lines", "Every world makes what the others can't. Outhold's iron, Cinder's fuel, Rime's aluminium. The rockets fly day and night. If one world stops, all of them do."],
	"h07": ["rime", "Cold", "Rime is quiet the way an empty house is quiet. The heavy ice under the craters is what the fusion people wanted. They never came."],
	"h08": ["rime", "The Wyrm", "Vey went to the ice altar alone. The beacon says she is still out there. The Wyrm says otherwise."],
	"h09": ["rime", "Last Entry", "We are leaving the machines running. The heaters, the vegetubes, the spreaders. If anyone comes after us, the worlds will be warmer than we found them. Keep them going. Don't stop."],
}


## The logs found on a body, in order.
static func for_body(body: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in LOGS:
		if LOGS[id][0] == body:
			out.append(id)
	return out

## Read once the air on Outhold can be breathed: the answer to the Holders' last entry.
const EPILOGUE := "You took off your helmet on Outhold today. The air was thin and cold and smelled of rain on warm stone, and it was enough. The Holders' heaters are still running beside yours; their vegetubes are buried under grass now. They asked whoever came after them to keep the machines going. Somebody did."
