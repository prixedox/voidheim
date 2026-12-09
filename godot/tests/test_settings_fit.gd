extends TestCase


func test_settings_scroll_in_their_page() -> void:
	# v14 Z2: the settings sit in a box that scrolls them up and down, never sideways, filling their page.
	var panel := VBoxContainer.new()
	panel.custom_minimum_size.x = 420
	var scroll := SettingsPanel.scrolled(panel)
	check(panel.get_parent() == scroll, "the panel isn't in the scroll")
	check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "the settings scroll sideways")
	check(scroll.size_flags_vertical & Control.SIZE_EXPAND != 0, "the scroll doesn't fill its page")
	check(scroll.follow_focus, "a pad's focus can leave the view")
	scroll.free()
