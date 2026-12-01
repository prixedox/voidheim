## The game's version, read from the one place it is kept: project.godot's application/config/version.
## The menu shows `Version.text()` in a corner; tools/release.sh names its zips after that same setting.
## Pure.
class_name Version
extends RefCounted


## "8.3.0", or "dev" when the project carries none.
static func number() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else "dev"


## What a corner of the menu shows: "Outhold 8.3.0".
static func text() -> String:
	return "%s %s" % [str(ProjectSettings.get_setting("application/config/name", "Outhold")), number()]
