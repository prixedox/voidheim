## The tutorial's card is on screen (v14 V3): its pane sits at the bottom right inside the window, not
## off it. The card's full-screen anchors once kept the empty rect it had when made, so the pane was drawn
## past the left edge and no player ever saw it; set_anchors_and_offsets_preset fills the screen. The room's
## card (v14 PT7) names where its copper is and fits too.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 60:
		await tree.process_frame
	var card: TutorialCard = m.tutorial_card
	card.show_step(6, "E", false, Vector2.ZERO)
	for i in 30:
		await tree.process_frame
	var screen := card.get_viewport_rect()
	var pane: Control = card.get("_pane")
	var at := pane.get_global_rect()
	if not screen.encloses(at):
		return "the tutorial card is at %s, off the %s screen" % [at, screen.size]
	if at.position.x < screen.size.x * 0.5 or at.end.y < screen.size.y * 0.75:
		return "the tutorial card is at %s, not at the bottom right" % at
	# v14 PT7: the room's card, the longest, says where the copper is, and still fits.
	card.show_step(Tutorial.index("room"), "B", false, Vector2.ZERO)
	for i in 30:
		await tree.process_frame
	var text: String = (card.get("_text") as Label).text
	if not text.to_lower().contains("copper ore"):
		return "the room's card doesn't say where the copper is: %s" % text
	at = pane.get_global_rect()
	if not screen.encloses(at):
		return "the room's card is at %s, off the %s screen" % [at, screen.size]
	card.show_step(-1, "", false, Vector2.ZERO)
	return ""
