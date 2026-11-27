extends SceneTree
## Bakes the glass bead atlas (BeadTextures.bake(), spec 15.33) into the
## game's assets/look/beads.png (BeadTextures.PATH, imported with the
## "image" importer; the editor reimports it on its next scan, or run
## `$GODOT --headless --path . --import`) and checks it: the file read back
## as a plain PNG must equal the atlas baked now, texel for texel.
##
## Run it after any change to the baking in src/ui/look/bead_textures.gd and
## commit the PNG: tests/unit/test_bead_textures.gd fails while the file and
## the code differ.
##
##   $GODOT --headless --path . --script res://screens/make_bead_atlas.gd
##   $GODOT --headless --path . --script res://screens/make_bead_atlas.gd -- --out /tmp/beads.png
## --out PATH writes the atlas somewhere else (to look at it) and leaves the
## game's file alone. Exit code: 0, or 1 when the bake or the check failed.

const BeadTextures := preload("res://src/ui/look/bead_textures.gd")


func _init() -> void:
	var path: String = ProjectSettings.globalize_path(BeadTextures.PATH)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--out")
	if at >= 0 and at + 1 < args.size():
		path = args[at + 1]
	var start: int = Time.get_ticks_msec()
	var atlas: Image = BeadTextures.bake()
	var error: Error = atlas.save_png(path)
	if error != OK:
		print("make_bead_atlas: could not write %s (%s)" % [path, error_string(error)])
		quit(1)
		return
	print("make_bead_atlas: baked %d x %d in %d ms -> %s" % [
		atlas.get_width(), atlas.get_height(), Time.get_ticks_msec() - start, path])
	# Read back as a plain file: the imported copy is stale until a rescan.
	var read: Image = Image.new()
	var same: bool = read.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK
	if same and read.get_format() != Image.FORMAT_RGBA8:
		read.convert(Image.FORMAT_RGBA8)
	same = same and read.get_data() == atlas.get_data()
	print("make_bead_atlas: the file %s" % ("matches" if same else "DIFFERS"))
	quit(0 if same else 1)
