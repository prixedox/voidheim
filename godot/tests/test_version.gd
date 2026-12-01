extends TestCase


func test_version_comes_from_the_project() -> void:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	check(v != "", "project.godot carries no application/config/version")
	check(Version.number() == v, "Version.number() isn't the project's: %s" % Version.number())
	check(Version.text().begins_with("Outhold "), "Version.text(): %s" % Version.text())
