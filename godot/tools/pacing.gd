## Prints the pacing model's report (sim/pacing.gd): `godot --headless --path godot --script res://tools/pacing.gd`.
## Every row with when it is met (hours into the run) and the work it took; then hours per world and the
## totals against the targets. docs/pacing.md holds a copy with what it says.
extends SceneTree


func _init() -> void:
	var p := Pacing.run()
	print("| Step | Met at (h) | Work (min) |")
	print("|---|---:|---:|")
	# By when each is met: goals the planet meets sit where the TI got there.
	var rows := p.rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.at) < float(b.at))
	for r: Dictionary in rows:
		var kind: String = r.kind
		var label := "%s %s" % [kind, r.name]
		if r.after_end:
			label += " (after the ending)"
		var at: float = r.at
		print("| %s | %s | %.0f |" % [label, "%.1f" % (at / 3600.0) if at >= 0.0 else "never", float(r.took) / 60.0])
	print("")
	print("| World | Hours |")
	print("|---|---:|")
	for b: String in Pacing.BODIES:
		print("| %s | %.1f |" % [b, float(p.by_body.get(b, 0.0)) / 3600.0])
	var end := p.end()
	print("")
	print("Breathable air: %.1f h. Beacon lit: %.1f h. Living World: %.1f h." % [p.at("goal", "breathable") / 3600.0, p.at("goal", "beacon") / 3600.0, p.at("stage", "living") / 3600.0])
	print("Run to the ending: %.1f h, of which assumed budgets (worlds, vaults, bosses) %.1f h." % [end / 3600.0, p.assumed / 3600.0])
	print("Meals and fuel kept up along the way: %.1f h." % (p.upkeep / 3600.0))
	for b: String in p.blocked:
		print("BLOCKED: " + b)
	quit()
