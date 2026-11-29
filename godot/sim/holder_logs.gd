## The Signal: logs of the Holders, the expedition that came before you. Each wreck holds one; read in
## order, they tell how the Holders came, built, terraformed and failed. Our own story. Pure data.
class_name HolderLogs
extends RefCounted

## id -> [world, title, text]
const LOGS := {
	"h01": ["outhold", "Landfall", "Day one on Outhold. The pods came down scattered; Ilse's is cracked open and the air in it is gone. We have iron, ice and a lot of rock. Vey says a moon this dead is a clean slate. I say it is a grave that hasn't been dug yet."],
	"h02": ["outhold", "The Queen", "The haze came in thicker last week, and something in the canyons woke with it. Big. We lost the cargo walker to it. Whatever it guards, the plasma cutters won't work without what's inside it."],
	"h03": ["outhold", "Blue", "The heaters ran for forty days and this morning the sky was blue. Not grey, not ochre. Blue. Nobody said anything for a long time."],
	"h04": ["cinder", "Furnace", "Cinder burns the soles of the boots through. The uranium is everywhere in the canyons, and so are the things that live on the heat. We built the first reactor rods here and sent them home on rockets."],
	"h05": ["cinder", "The Titan", "The morning Outhold's sky turned blue, something under Cinder's dunes woke and came up. Three ships' crews against one creature. We won, mostly. The heart it carried still glows on the bench."],
	"h06": ["cinder", "Supply Lines", "Every world makes what the others can't. Outhold's iron, Cinder's fuel, Rime's aluminium. The rockets fly day and night. If one world stops, all of them do."],
	"h07": ["rime", "Cold", "Rime is quiet the way an empty house is quiet. The heavy ice under the craters is what the fusion people wanted. They never came."],
	"h08": ["rime", "The Wyrm", "When Outhold's ice thawed, Rime's craters began to hum. Vey went down alone to see what was waking. The beacon says she is still out there. The Wyrm says otherwise."],
	"h09": ["rime", "Last Entry", "We are leaving the machines running. The heaters, the vegetubes, the spreaders. If anyone comes after us, the worlds will be warmer than we found them. Keep them going. Don't stop."],
}


## Field notes, found at crashed probes and signal beacons, nearest the landing site first: who Ilse and
## Vey were, why the Holders left, what the machines were for. id -> [world, title, text]
const NOTES := {
	"n01": ["outhold", "Ilse's Pod", "Ilse built the first heater out of the wreck of her own pod. She said a machine that warms a world should start with the thing that nearly killed you."],
	"n02": ["outhold", "Survey Probe 7", "Probe 7: crust rich in iron, ice under the basalt, no magnetic field worth the name. In the margin, in Vey's hand: \"So we make the air faster than the sun strips it. Simple.\""],
	"n03": ["outhold", "Why We Came", "Home ran out of room before it ran out of people. We signed up to hold three dead moons until they were worth living on. Holding, not owning. That was the word on the contract."],
	"n04": ["outhold", "Beacon Loop", "Beacon set to repeat until somebody answers. If you can hear this: the pods came down east of the craters, the air isn't ours yet, and the coffee is terrible."],
	"n05": ["cinder", "Refit", "Every suit had to be refitted for Cinder. Vey cut the cooling loops out of the dead suits and ran them through the live ones. Nobody asked whose suits they had been."],
	"n06": ["cinder", "Reactor Notes", "Cinder's rods kept the Outhold heaters burning through the long nights. Without the furnace moon the blue sky would have taken a hundred years, not forty days."],
	"n07": ["cinder", "Ilse and Vey", "Ilse wants to go home. Vey says there is no home to go to: it's all here now, on three moons, in a hundred machines. They didn't speak for a week."],
	"n08": ["cinder", "Recall", "The recall came on the long band today. Funding withdrawn, every crew to the pickup at Rime. Six weeks. The machines can't come with us."],
	"n09": ["rime", "Pickup", "The ship that came for us at Rime was smaller than promised. Forty seats, and fifty-one of us. Vey gave up hers before anyone could argue."],
	"n10": ["rime", "Ice Core", "The fusion people wanted Rime's heavy ice to light a dozen worlds. All that's here is us, the ice, and a beacon nobody is listening to."],
	"n11": ["rime", "Vey's Beacon", "This is Vey. I'm staying with the machines. Someone has to keep Rime's vents open until whoever comes next. Tell Ilse the coffee is still terrible."],
	"n12": ["rime", "Last Probe", "Last probe away, toward Outhold, with every map we made. Whoever finds it: the machines remember what to do. You only have to keep them fed."],
	"n13": ["verdance", "Seed Vault", "Verdance was the seed vault: every spore and cutting we meant to plant on the three moons, kept warm under glass. Ilse ran it. She said a vault is a promise you keep in the dark."],
	"n14": ["verdance", "Breach", "The glass cracked in the quake and the vault breathed out. Fourteen years of growth in four months. The filters on the suits were never meant for air that is mostly spores."],
	"n15": ["verdance", "The Mother", "Something in the swamp is gathering the growth to itself, the way a hive gathers to a queen. When Outhold greened, it woke. Ilse called it the Bloom Mother and would not go near it."],
	"n17": ["shard_belt", "The Shattering", "This was a moon once, the survey says, before something big hit it and it came apart. The pieces never fell back together. They just hang here, turning, with the dark between them going down forever. Vey called it the Belt. Nobody walked it twice for fun."],
	"n18": ["shard_belt", "Iridium", "The deep lodes in the shards are iridium, more than the whole home system ever mined. The warship came for it. The Holders didn't own a warship; the warship owned itself, mostly, by the end."],
	"n19": ["shard_belt", "The Hulk", "The warship's crew were gone before we came. Its defences weren't. The drones still patrol its wreck and the core still thinks it's at war. When Outhold's forests grew it woke properly. Don't go near the canyon shards without a shield."],
	"n20": ["shard_belt", "Holding On", "Vey's last note from the Belt: \"Bring the iridium home and finish the beacon. If anyone ever answers, tell them we held.\""],
	"n16": ["verdance", "Ilse's Choice", "Ilse took the last seat off Verdance. She left a note for Vey on the vault door: keep the moons, I'll keep the seeds. I don't know if she meant to come back. The seeds are still here."],
}


## The field notes of a body, in reading order.
static func notes_for(body: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in NOTES:
		if NOTES[id][0] == body:
			out.append(id)
	return out

## The logs found on a body, in order.
static func for_body(body: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in LOGS:
		if LOGS[id][0] == body:
			out.append(id)
	return out

## Read once the air on Outhold can be breathed: the answer to the Holders' last entry.
const EPILOGUE := "You took off your helmet on Outhold today. The air was thin and cold and smelled of rain on warm stone, and it was enough. The Holders' heaters are still running beside yours; their vegetubes are buried under grass now. They asked whoever came after them to keep the machines going. Somebody did."
