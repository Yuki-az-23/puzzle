extends SceneTree
## Bakes the film grain tiles of 1x, 2x and 3x into screens/look_showcase/grain/
## (FilmGrain.bake) and checks them: each file read back must equal a tile
## made again now, texel for texel.
##
##   $GODOT --headless --path . --script res://screens/look_showcase/bake_grain.gd
## Exit code: 0, or 1 when a bake or a check failed.

const FilmGrain := preload("res://screens/look_showcase/film_grain.gd")


func _init() -> void:
	var dir: String = ProjectSettings.globalize_path(FilmGrain.BAKED_DIR)
	var start: int = Time.get_ticks_msec()
	var error: Error = FilmGrain.bake(dir)
	if error != OK:
		print("bake_grain: failed (%s)" % error_string(error))
		quit(1)
		return
	print("bake_grain: baked %s in %d ms" % [FilmGrain.BAKED_SIDES, Time.get_ticks_msec() - start])
	var failures: int = 0
	for side: int in FilmGrain.BAKED_SIDES:
		var read: Image = FilmGrain.baked_image(side)
		var made: Image = (FilmGrain._make(side) as Dictionary)["image"]
		var same: bool = read != null and read.get_data() == made.get_data()
		print("bake_grain: grain_%d.png %s" % [side, "matches" if same else "DIFFERS"])
		if not same:
			failures += 1
	quit(1 if failures > 0 else 0)
