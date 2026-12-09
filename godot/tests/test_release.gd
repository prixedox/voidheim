## The release's own files (v14 R2): the Windows icon holds every size the export asks for (it warned of 64
## and 128 missing when the icon held only its 256 px render).
extends TestCase

const ICO := "res://art/icon.ico"
const SIZES := [16, 32, 48, 64, 128, 256]


func test_the_windows_icon_holds_every_size() -> void:
	var data := FileAccess.get_file_as_bytes(ICO)
	check(data.size() > 6 and data.decode_u16(2) == 1, "%s isn't an icon" % ICO)
	if data.size() <= 6:
		return
	var found := []
	for i in data.decode_u16(4):
		var side := data[6 + 16 * i]
		found.append(256 if side == 0 else side)
	for size: int in SIZES:
		check(found.has(size), "%s has no %d px image (has %s)" % [ICO, size, found])
