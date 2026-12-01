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
	"h10": ["verdance", "Greenhouse", "Verdance was never meant to be lived on, only grown on. We came to tend the seed vault for a season. The season has lasted three years, and the glass sweats every morning like it is breathing."],
	"h11": ["verdance", "Filters", "The spore count doubled again. We swap filters every hour now and still cough at night. Ilse says the growth isn't hostile; it just doesn't know we're here. I'm not sure that's better."],
	"h12": ["verdance", "Last Seeds", "Ilse packed the seed ledger and the hardiest cuttings for the trip to Rime. The rest she left growing. \"They'll keep,\" she said. \"Everything here keeps. That's the trouble.\""],
	"h13": ["shard_belt", "Into the Belt", "We flew the cutter into the Belt on Vey's word that the shards held what the Beacon's lens needs. Light gravity, no air, and the dark under every step. Nobody slept the first night."],
	"h14": ["shard_belt", "Drones", "The warship's drones found us on the third day. They don't talk and they don't stop. We lost the cutter's hold and half the iridium with it. Vey says we take what we have and go."],
	"h15": ["shard_belt", "Turning Back", "Not enough iridium for the lens, not enough fuel to stay. We left the drawings in the vault for whoever comes next, and set the beacon on the long loop. Somebody will finish it. Somebody always does."],
	# v12, the story: three more to a world, so every wreck holds one. They carry the turn of the story:
	# the recall was Meridian's, not the Council's, and the forty who left never reached home.
	"h16": ["outhold", "Contract", "The Holding Council's contract, pinned above the galley: hold the three moons, make them breathe, hand them on to whoever the Council sends. Under it someone has pinned a second sheet, Meridian Concern's, promising a bonus per tonne of iridium. Nobody admits to pinning it."],
	"h17": ["outhold", "Night Shift", "Ilse and I take the heater watch together now. She talks about the seed vault and I talk about the Beacon, and around two in the morning we both stop talking and just listen to the heaters run. It's the best sound on this moon."],
	"h18": ["outhold", "Meridian's Man", "A Meridian courier landed today, uninvited, with a sealed packet for Vey. She read it on the pad and burned it in the heater. All she would say was: \"They want the Belt. They don't care what's standing on the way to it.\""],
	"h19": ["cinder", "Long Band", "The recall came on the long band, signed by the Council. Vey ran the signature through the reactor's old cipher deck three times. The Council's seal was right. The relay it came through was Meridian's."],
	"h20": ["cinder", "Rods for Rime", "We load the last rods for Rime ourselves. The rocket crews are already packing. If the recall is real, the furnace moon goes cold in a month. If it isn't, we just handed the moons to whoever sent it."],
	"h21": ["cinder", "Burned Packet", "Vey told me what the courier's packet said, finally. Meridian would carry us all home, free, if we left the moons empty by the season's end. Empty. Not kept, not held. Empty, so their warship could strip the Belt without witnesses."],
	"h22": ["rime", "Forty Seats", "The pickup ship flies Meridian's colours under the Council paint. Forty seats. Ilse wanted to stay; Vey made her go. \"Somebody has to tell the Council what was done here,\" she said. \"Somebody has to be believed.\""],
	"h23": ["rime", "Lights Out", "The pickup left at dawn. I watched its drive light climb until it was just another star. Then it turned, not home but outward, toward the Belt. Vey saw it too. She didn't say a word. She went back to the vents."],
	"h24": ["rime", "Still Here", "Day ninety alone at the vents. The pickup's transponder stopped at the Belt's far relay and never moved again. Cold sleep, maybe, if they're lucky. Somebody will have to call them home. Somebody has to light the Beacon."],
	"h25": ["verdance", "Under Glass", "The seed vault doesn't need us. That's what the growth tells me every morning, pressing against the glass. It needs a world to go to. Outhold, maybe, one day, when the air is ready."],
	"h26": ["verdance", "Ilse's Message", "A message from the pickup ship, half a year late, half of it lost in the relays: \"...not going home... the Belt... Meridian's... we're asleep, Vey, all forty... wake us when it's ours again...\""],
	"h27": ["verdance", "Keeping", "If you are reading this, you came here on someone's word. Ask whose. The Holders came on the Council's and were sent away on Meridian's. Whatever you came for, the seed vault will still be here when you've decided."],
	"h28": ["shard_belt", "Far Relay", "The far relay at the Belt's edge still turns. Inside it, forty sleepers in a ship that was told to wait for an order that never came. The relay will wake them for one signal only: the Beacon's."],
	"h29": ["shard_belt", "Warship's Orders", "We cracked one drone's memory: Meridian's orders, standing since before we landed. Strip the Belt. Hold the relay. Answer no call from the moons. The warship never thought of itself as anything but obedient."],
	"h30": ["shard_belt", "Vey's Last", "Vey's last log, recorded on the shard where she fell: \"The lens wants iridium, the Beacon wants a breathing world under it. Give it both and it calls the sleepers home, not Meridian. Whoever you are: it's your moon now. Hold it.\""],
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
	# Survey notes on the creatures, two to a world, after its story notes (v11, I8's leftovers).
	"n21": ["outhold", "Ground That Bites", "Vey's survey card: the Dune Borers come up under you, not at you. Listen for the grinding and the rumble, then step off the spot. The Rag Scuttlers never bite at all; they steal. Never leave a pack lying near the dunes."],
	"n22": ["outhold", "Kites and Spitters", "Ilse sketched the Dust Kites riding the crater thermals, and swore they dive at anything that stands still. The Grit Spitters gurgle before they throw. The glob lands where you were, so be somewhere else."],
	"n23": ["cinder", "Hounds", "Cinder Hounds run in threes and fours, more at night. Wake one and the rest come. The Slag Spitters gurgle like a kettle before they lob their molten globs. Ash Kites hang in the canyon updrafts. Look up."],
	"n24": ["rime", "Howlers and Borers", "Rime Howlers hunt in packs on the ice; the howl means the rest are coming. Frost Borers tunnel under the crust and grind as they rise. The snow itself waits in the basalt fields: a Snow Lurker looks like a drift until you step on it."],
	"n25": ["verdance", "What Grows Teeth", "Ilse's list of what in the swamp is not a plant: Vine Stalkers, Spore Spitters (they gurgle; move), Canopy Gliders, and the Thorn Hounds that run the ice and basalt in packs. She wrote the Bloom Mother's name last, and underlined it."],
	"n26": ["shard_belt", "Drones and Drifters", "Every Hulk Sentry the warship left throws what it throws in an arc: step aside and it misses. The Drift Borers are worse. They chew through a shard's dust and come up under your boots with iridium in their bellies. Vey said it was the only easy iridium in the Belt, and the only lie she ever told me."],
}


## Vault records, one on each Holder vault's terminal (see Vaults), two to a world: the Holders' plan for
## the Beacon, from its frame drawings to the last word from the Belt. id -> [world, title, text]
const RECORDS := {
	"v01": ["outhold", "Vault Charter", "Vault One, Outhold. Sealed by order of the Holding Council. Inside: the survey cores, the first heater plans, and the frame drawings for the Beacon. If the recall comes before the Beacon is lit, these drawings are the only copy."],
	"v02": ["outhold", "Beacon Frame", "The Beacon isn't a radio. It's a lens, a hundred metres of it, that folds a signal tight enough to cross between stars. Vey drew the frame on the back of a ration crate. The frame wants Outhold's iron and Cinder's fire. The lens wants something we haven't found yet."],
	"v03": ["cinder", "Hot Vault", "We dug the Cinder vault down where the rock stays cool. The reactor drawings are here, and the fuel tables. The Beacon will drink power like a city; nothing smaller than fusion will light it."],
	"v04": ["cinder", "Argument", "Ilse says the Beacon is vanity: spend the power on heaters and grow the air. Vey says air grows itself once you start it, and nobody will ever come if nobody calls. Both of them are right, which is the worst kind of argument."],
	"v05": ["rime", "Cold Storage", "The Rime vault keeps what mustn't thaw: the heavy-ice samples, the fusion cell designs. A dozen cells would light the Beacon for an hour. An hour is enough for the signal to leave."],
	"v06": ["rime", "Vey's Map", "Vey has marked the Beacon's site on Outhold's plains, by the first landing. \"Where it started,\" she said. She drew the foundation in the frost on the vault window, then wiped it away and wrote it down properly."],
	"v07": ["verdance", "Seed Ledger", "The seed vault's ledger, copied here before the breach: four thousand cuttings, ninety spore lines, eleven grasses that take on basalt. Ilse's note in the margin: \"When the Beacon calls, this is what we promise them. A world that will grow.\""],
	"v08": ["verdance", "Overgrown", "The lower rooms are full of growth now; the cuttings found the cracks. I came down to save the ledger and found it had saved itself. The spores carry it, in a way. Everything we planted remembers."],
	"v09": ["shard_belt", "The Lens", "Under the warship's shadow lie the iridium lodes. Iridium is the lens: nothing else holds the fold. We cut what we could carry before the drones woke. Not enough. Never enough."],
	"v10": ["shard_belt", "To Whoever Holds", "Last record, Belt vault. The drawings are complete: the frame, the lens, the cells, the seed ledger. Everything the Beacon needs is on these moons. If you are reading this, you have walked every one of them. Light it. Tell them we held."],
}


## The vault records of a body, in order.
static func records_for(body: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in RECORDS:
		if RECORDS[id][0] == body:
			out.append(id)
	return out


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
## The end of the story: the Beacon lit (v11 J6).
const BEACON_EPILOGUE := "The Beacon woke at dusk. Its light went up through Outhold's new air, past the belt and the ring, the way the drawings said it would, and the old Holder relays out there answered one by one. Nobody knows yet who is listening at the far end. But the Holders left a light on for whoever came after, and now you have too: anyone out there will see that this moon is kept, and that it breathes."
