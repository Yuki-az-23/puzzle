extends RefCounted
## Keeps a player's save and settings across the game's change of name
## (spec 15.20).
##
## Godot derives the folder behind user:// from application/config/name, and
## the project sets no custom user dir. When the game was renamed from its
## working name to "Equilibrium", user:// therefore moved to a new, empty
## folder next to the old one on desktop builds, and save.cfg / settings.cfg
## stayed behind. This script copies them over, once:
##
##     const LegacyUserData := preload("res://src/systems/legacy_user_data.gd")
##     LegacyUserData.adopt_at_startup("save.cfg")   # before the first load
##
## Contract:
## - A COPY, never a move: the old folder is left as it is, so an older build
##   still finds its files.
## - Only when the new folder has no such file yet. A file that exists, even
##   an empty one, is the player's and is never overwritten, so this runs at
##   most once per file and progress made under the new name always wins.
## - Never an error: a missing old folder, a file that cannot be read or
##   written, or a platform without a folder per project (the web keeps
##   user:// in the browser, not under the project's name) changes nothing.
## - adopt_at_startup() does nothing in a headless run. Tests and tools run
##   headless with the real autoloads; they must not create the new folder's
##   files from the old ones before the player first starts the renamed game
##   (a copy made too early would hide progress made after it).
## - LEGACY_FOLDERS are folder names on disk (internal ids, like a file
##   name): they are never shown.

## Folder names user:// had under earlier names of the project, newest first.
const LEGACY_FOLDERS: Array[String] = ["The Operator Matrix"]


## Copies `file_name` into user:// from the folder of an earlier project name
## when user:// has none. True when a file was copied. See the contract.
static func adopt_at_startup(file_name: String) -> bool:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return false
	var current: String = OS.get_user_data_dir()
	for folder: String in LEGACY_FOLDERS:
		if adopt(file_name, current, current.get_base_dir().path_join(folder)):
			return true
	return false


## Copies `old_dir`/`file_name` to `new_dir`/`file_name` when the first
## exists and the second does not. True when the file was copied. The two
## directories are absolute paths (or user:// paths in a test).
static func adopt(file_name: String, new_dir: String, old_dir: String) -> bool:
	if file_name.is_empty() or new_dir.is_empty() or old_dir.is_empty():
		return false
	if new_dir.simplify_path() == old_dir.simplify_path():
		return false
	var target: String = new_dir.path_join(file_name)
	var source: String = old_dir.path_join(file_name)
	if FileAccess.file_exists(target) or not FileAccess.file_exists(source):
		return false
	var reader: FileAccess = FileAccess.open(source, FileAccess.READ)
	if reader == null:
		return false
	var bytes: PackedByteArray = reader.get_buffer(reader.get_length())
	reader.close()
	if not DirAccess.dir_exists_absolute(new_dir) and DirAccess.make_dir_recursive_absolute(new_dir) != OK:
		return false
	var writer: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if writer == null:
		return false
	writer.store_buffer(bytes)
	writer.close()
	return true
