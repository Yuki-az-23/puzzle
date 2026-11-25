extends SceneTree
## Bakes the film grain tiles of 1x, 2x and 3x (FilmGrain.bake) into both
## places: the game's assets/look/grain/ (FilmGrain.BAKED_DIR, imported with
## the "image" importer; the editor reimports them on its next scan) and the
## showcase's screens/look_showcase/grain/ (SHOWCASE_DIR, plain
## files), and checks them: each file read back as a plain PNG must equal a
## tile made again now, texel for texel.
##
##   $GODOT --headless --path . --script res://screens/look_showcase/bake_grain.gd
## Exit code: 0, or 1 when a bake or a check failed.

const FilmGrain := preload("res://src/ui/look/film_grain.gd")
## The showcase's plain copy (the folder has a .gdignore).
const SHOWCASE_DIR: String = "res://screens/look_showcase/grain/"


func _init() -> void:
	var start: int = Time.get_ticks_msec()
	for place: String in [FilmGrain.BAKED_DIR, SHOWCASE_DIR]:
		var error: Error = FilmGrain.bake(ProjectSettings.globalize_path(place))
		if error != OK:
			print("bake_grain: failed in %s (%s)" % [place, error_string(error)])
			quit(1)
			return
	print("bake_grain: baked %s in %d ms" % [FilmGrain.BAKED_SIDES, Time.get_ticks_msec() - start])
	var failures: int = 0
	for side: int in FilmGrain.BAKED_SIDES:
		# Read back as plain files: the imported copy is stale until a rescan.
		var read: Image = _plain(FilmGrain.BAKED_DIR, side)
		var showcase: Image = _plain(SHOWCASE_DIR, side)
		var made: Image = (FilmGrain._make(side) as Dictionary)["image"]
		var same: bool = read != null and read.get_data() == made.get_data() \
			and showcase != null and showcase.get_data() == made.get_data()
		print("bake_grain: grain_%d.png %s" % [side, "matches" if same else "DIFFERS"])
		if not same:
			failures += 1
	quit(1 if failures > 0 else 0)


func _plain(dir: String, side: int) -> Image:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(dir.path_join("grain_%d.png" % side))
	var image := Image.new()
	if bytes.is_empty() or image.load_png_from_buffer(bytes) != OK:
		return null
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image
