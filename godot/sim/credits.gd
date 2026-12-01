## The credits that roll after the Beacon is lit (and from the title). Pure.
class_name Credits
extends RefCounted

## As [heading, lines]. A heading of "" is lines of their own between sections.
const ROLL := [
	["OUTHOLD", ["A survival game about one cold moon and the people who kept it."]],
	["Made by", ["prixedox"]],
	["Built with", ["Godot Engine 4.7", "Blender 5.3 (every model built by script)", "my-games-engine (the shared engine)"]],
	["With thanks to the games it learned from", ["Valheim", "Satisfactory", "The Planet Crafter", "Space Engineers"]],
	["Code, models, sound and words", ["Written with Claude, by Anthropic"]],
	["", ["The Holders kept the machines going. So did you.", "", "Thank you for playing."]],
]

## Seconds the credits take to roll past.
const SECONDS := 48.0


## The credits as BBCode, centred, headings dim and small over their names.
static func text() -> String:
	var out := "[center]"
	for section: Array in ROLL:
		if section[0] != "":
			out += "[color=#8a96a0][font_size=16]%s[/font_size][/color]\n" % String(section[0]).to_upper()
		for line: String in section[1]:
			out += "%s\n" % line
		out += "\n\n"
	return out + "[/center]"


## Seconds to hold a caption of the opening or ending: long enough to read it.
static func hold(text: String) -> float:
	return clampf(text.length() * 0.06, 2.5, 6.5)
