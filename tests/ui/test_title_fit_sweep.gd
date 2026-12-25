extends SceneTree
## Headless fit sweep of the title with its stage drawn (entry menu plan T6).
##
##   godot --headless --path . --script res://tests/ui/test_title_fit_sweep.gd
##   ... -- --print      also print the measured table (one line per state)
##   ... -- 960x540      only the sizes whose name contains one of the texts
##
## It runs res://src/main/main.tscn with the real autoloads and opens the
## title in every state of the matrix: the sizes of SIZES (sideways, tall
## sideways, upright) x font scale 0.8 / 1.0 / 1.5 / 2.0 x both contrast
## modes x English / Hebrew x key hints shown / hidden (a touch phone) x a
## fresh save (no Levels button, no stars row) / progress (records on levels
## 1 and 11-45: Levels and the stars shown, Play's subline names level 46). The
## phones held sideways of PHONE_SIZES (spec 15.35, amended 2026-12-03: the
## title is laid out at the phone's own size there) are in the matrix with
## the key hints hidden only, because only a touch phone is that form (a
## desktop window of that size is the landscape form, measured by
## test_menus_smoke's landscape passes); their EXPECTED line is the touch
## state, and the title there may scroll above font scale 1.0, as upright.
## Graphics are Full and motion is on, so the stage is living in normal
## contrast and the still picture in high contrast. In each state:
##   - the arrangement and tier are those of EXPECTED for the size and font
##     scale (English, keys shown, progress; test_menus_smoke's
##     STAGE_DROPPED agrees), or of VARIANTS where Hebrew, hidden key hints
##     (one row less) or a fresh save (no stars row) measure another; the
##     contrast mode never changes them;
##   - Levels and the stars row are shown exactly with progress, and Play's
##     subline names a level;
##   - the title fits without scrolling (upright above font scale 1.0 the
##     page may scroll, spec 15.25), every button is on screen and at least
##     44 px tall, no text is under 12 px, nothing sticks out at the side;
##   - with a stage: the band lies inside the window and apart from the
##     column, the footer and the language bar (folded and open); the pills
##     stand on the baseline inside the band and the window; the four
##     drawn labels are at least 12 px, inside the band, apart from each
##     other; the still picture's beads (high contrast) lie inside the band;
##   - with a living stage (English, keys shown, no progress: the inside of
##     the band does not depend on the others): one whole cycle is played
##     with step(); every bead (its disc, at its stack scale) stays inside
##     the band (which holds columns 0 to 9 whole,
##     TitleLayout.STAGE_SPAN_CELLS), on the baseline, out of the column
##     and above the footer.
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files; everything
## is put back at the end. Exit code = number of failed checks (99 = hung).

const GameTypes := preload("res://src/systems/game_types.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const TitleStage := preload("res://src/systems/title_stage.gd")
const TitleStageView := preload("res://src/menus/title_stage_view.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Particle := preload("res://src/particles/particle.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_title_fit_sweep_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_title_fit_sweep_settings.cfg"
const WATCHDOG_SEC: float = 900.0
const FRAME: float = 1.0 / 60.0

## The window sizes: sideways (1366x1024 is a tall sideways tablet, laid
## out at 1280x960), then upright (768x1024 is laid out at 668x890).
const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1024, 600), Vector2i(960, 540), Vector2i(1366, 1024),
	Vector2i(390, 664), Vector2i(360, 560), Vector2i(430, 740), Vector2i(768, 1024),
]
## Phones held sideways (UiStyle.FORM_SIDEWAYS, touch only): 568x270 and
## 752x290 are laid out at 280 high (589x280, 777x280), the rest at their
## own size.
const PHONE_SIZES: Array[Vector2i] = [
	Vector2i(568, 270), Vector2i(667, 325), Vector2i(752, 290), Vector2i(844, 390), Vector2i(870, 350),
]
const SCALES: Array[float] = [0.8, 1.0, 1.5, 2.0]

## The measured arrangement and tier per "WxH font S" in English with the
## key hints shown and progress, with the stage drawn; high contrast never
## changes them. Where the stage gives way the window
## has no room for the band beside or above the column; the targets of the
## plan (T6) are kept: 1280x720, 1024x600 and 960x540 keep the stage at
## font 1.0, and 390x664 keeps TOP.
const EXPECTED: Dictionary = {
	"1280x720 font 0.8": ["side", 0],  # view 1280x720
	"1280x720 font 1.0": ["side", 0],  # view 1280x720
	"1280x720 font 1.5": ["side", 0],  # view 1280x720
	"1280x720 font 2.0": ["quiet", 3],  # view 1280x720
	"1024x600 font 0.8": ["side", 0],  # view 1024x600
	"1024x600 font 1.0": ["side", 0],  # view 1024x600
	"1024x600 font 1.5": ["side", 2],  # view 1024x600
	"1024x600 font 2.0": ["quiet", 5],  # view 1024x600
	"960x540 font 0.8": ["side", 0],  # view 960x540
	"960x540 font 1.0": ["side", 0],  # view 960x540
	"960x540 font 1.5": ["side", 3],  # view 960x540
	"960x540 font 2.0": ["quiet", 5],  # view 960x540
	"1366x1024 font 0.8": ["side", 0],  # view 1280x960
	"1366x1024 font 1.0": ["side", 0],  # view 1280x960
	"1366x1024 font 1.5": ["side", 0],  # view 1280x960
	"1366x1024 font 2.0": ["side", 2],  # view 1280x960
	"390x664 font 0.8": ["top", 0],  # view 390x664
	"390x664 font 1.0": ["top", 0],  # view 390x664
	"390x664 font 1.5": ["quiet", 3],  # view 390x664
	"390x664 font 2.0": ["quiet", 5],  # view 390x664
	"360x560 font 0.8": ["top", 0],  # view 360x560
	"360x560 font 1.0": ["top", 3],  # view 360x560
	"360x560 font 1.5": ["quiet", 3],  # view 360x560
	"360x560 font 2.0": ["quiet", 4],  # view 360x560
	"430x740 font 0.8": ["top", 0],  # view 430x740
	"430x740 font 1.0": ["top", 0],  # view 430x740
	"430x740 font 1.5": ["top", 4],  # view 430x740
	"430x740 font 2.0": ["quiet", 3],  # view 430x740
	"768x1024 font 0.8": ["top", 0],  # view 668x890
	"768x1024 font 1.0": ["top", 0],  # view 668x890
	"768x1024 font 1.5": ["top", 0],  # view 668x890
	"768x1024 font 2.0": ["top", 3],  # view 668x890
	# Phones held sideways (touch only; spec 15.35, amended 2026-12-03),
	# laid out at their own size. Only 844x390 and 870x350 are tall enough
	# for the band beside the column at font 1.0; the three lower phones and
	# every phone above font 1.0 give QUIET, the column alone (the band needs
	# its ten columns whole, TitleLayout.STAGE_SPAN_CELLS). Hebrew and a
	# fresh save measure the same.
	"568x270 font 0.8": ["quiet", 3],  # view 589x280
	"568x270 font 1.0": ["quiet", 4],  # view 589x280
	"568x270 font 1.5": ["quiet", 5],  # view 589x280
	"568x270 font 2.0": ["quiet", 5],  # view 589x280
	"667x325 font 0.8": ["quiet", 3],  # view 667x325
	"667x325 font 1.0": ["quiet", 3],  # view 667x325
	"667x325 font 1.5": ["quiet", 5],  # view 667x325
	"667x325 font 2.0": ["quiet", 5],  # view 667x325
	"752x290 font 0.8": ["quiet", 3],  # view 752x290
	"752x290 font 1.0": ["quiet", 3],  # view 752x290
	"752x290 font 1.5": ["quiet", 5],  # view 752x290
	"752x290 font 2.0": ["quiet", 5],  # view 752x290
	"844x390 font 0.8": ["side", 1],  # view 844x390
	"844x390 font 1.0": ["side", 2],  # view 844x390
	"844x390 font 1.5": ["quiet", 3],  # view 844x390
	"844x390 font 2.0": ["quiet", 5],  # view 844x390
	"870x350 font 0.8": ["side", 2],  # view 870x350
	"870x350 font 1.0": ["side", 3],  # view 870x350
	"870x350 font 1.5": ["quiet", 4],  # view 870x350
	"870x350 font 2.0": ["quiet", 5],  # view 870x350
}

## The states whose language, key hints or save give another tier, by
## "WxH font S" plus, in this order, "he", "touch" (key hints hidden) and
## "fresh" (no star yet), e.g. "... he touch fresh"; every other state
## measures what EXPECTED says. The 960x540 font 2.0 tiers depend on how
## many lines the title pitch takes (a longer pitch gives another tier).
const VARIANTS: Dictionary = {
	"1280x720 font 2.0 fresh": ["side", 2],
	"1024x600 font 2.0 fresh": ["quiet", 3],
	"960x540 font 1.5 fresh": ["side", 2],
	"960x540 font 2.0 fresh": ["quiet", 3],
	"1366x1024 font 2.0 fresh": ["side", 0],
	"360x560 font 2.0 fresh": ["quiet", 5],
	"1280x720 font 2.0 touch fresh": ["side", 1],
	"1024x600 font 1.5 touch fresh": ["side", 1],
	"1024x600 font 2.0 touch fresh": ["quiet", 3],
	"960x540 font 1.5 touch fresh": ["side", 2],
	"960x540 font 2.0 touch fresh": ["quiet", 3],
	"1366x1024 font 2.0 touch fresh": ["side", 0],
	"390x664 font 1.5 touch fresh": ["top", 4],
	"390x664 font 2.0 touch fresh": ["quiet", 3],
	"360x560 font 1.0 touch fresh": ["top", 0],
	"360x560 font 2.0 touch fresh": ["quiet", 3],
	"430x740 font 1.5 touch fresh": ["top", 0],
	"768x1024 font 2.0 touch fresh": ["top", 1],
	"1280x720 font 2.0 he fresh": ["side", 2],
	"1024x600 font 2.0 he fresh": ["quiet", 3],
	"960x540 font 1.5 he fresh": ["side", 2],
	"960x540 font 2.0 he fresh": ["quiet", 3],
	"1366x1024 font 2.0 he fresh": ["side", 0],
	"360x560 font 2.0 he fresh": ["quiet", 5],
	"1280x720 font 2.0 he touch fresh": ["side", 1],
	"1024x600 font 1.5 he touch fresh": ["side", 1],
	"1024x600 font 2.0 he touch fresh": ["quiet", 3],
	"960x540 font 1.5 he touch fresh": ["side", 2],
	"960x540 font 2.0 he touch fresh": ["quiet", 3],
	"1366x1024 font 2.0 he touch fresh": ["side", 0],
	"390x664 font 1.5 he touch fresh": ["top", 4],
	"390x664 font 2.0 he touch fresh": ["quiet", 3],
	"360x560 font 1.0 he touch fresh": ["top", 0],
	"360x560 font 2.0 he touch fresh": ["quiet", 3],
	"430x740 font 1.5 he touch fresh": ["top", 0],
	"768x1024 font 2.0 he touch fresh": ["top", 1],
	"1280x720 font 2.0 touch": ["side", 2],
	"1024x600 font 1.5 touch": ["side", 1],
	"1024x600 font 2.0 touch": ["quiet", 3],
	"960x540 font 1.5 touch": ["side", 2],
	"960x540 font 2.0 touch": ["quiet", 4],
	"1366x1024 font 2.0 touch": ["side", 0],
	"390x664 font 1.5 touch": ["top", 4],
	"390x664 font 2.0 touch": ["quiet", 3],
	"360x560 font 1.0 touch": ["top", 0],
	"430x740 font 1.5 touch": ["top", 0],
	"768x1024 font 2.0 touch": ["top", 1],
	"1280x720 font 2.0 he": ["side", 2],
	"1024x600 font 2.0 he": ["quiet", 3],
	"960x540 font 2.0 he": ["quiet", 4],
	"1366x1024 font 2.0 he": ["side", 0],
	"1280x720 font 2.0 he touch": ["side", 1],
	"1024x600 font 1.5 he touch": ["side", 1],
	"1024x600 font 2.0 he touch": ["quiet", 3],
	"960x540 font 1.5 he touch": ["side", 2],
	"960x540 font 2.0 he touch": ["quiet", 3],
	"1366x1024 font 2.0 he touch": ["side", 0],
	"390x664 font 1.5 he touch": ["top", 4],
	"390x664 font 2.0 he touch": ["quiet", 3],
	"360x560 font 1.0 he touch": ["top", 0],
	"430x740 font 1.5 he touch": ["top", 0],
	"768x1024 font 2.0 he touch": ["top", 1],
}

var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _events: Node = null
var _settings: Node = null
var _save: Node = null
var _main: Control = null
var _print: bool = false
var _filters: PackedStringArray = PackedStringArray()
var _table: PackedStringArray = PackedStringArray()
var _variant_table: PackedStringArray = PackedStringArray()


class ErrorCatcher:
	extends Logger
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--print":
			_print = true
		elif not arg.begins_with("--"):
			_filters.append(arg)
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds" % int(WATCHDOG_SEC))
	quit(99)


# Only failures are printed (the sweep has thousands of checks).
func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		print("  FAIL  %s" % what)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen")
	return node as Control if node is Control else null


func _navigate(screen: StringName) -> void:
	_events.emit_signal(&"navigate", screen, {})
	await _frames(4)


func _wanted(size: Vector2i) -> bool:
	if _filters.is_empty():
		return true
	var name: String = "%dx%d" % [size.x, size.y]
	for text: String in _filters:
		if name.contains(text):
			return true
	return false


func _run() -> void:
	print("")
	print("=== title fit sweep ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	if _events == null or _settings == null or _save == null:
		print("  FAIL  the autoloads are missing")
		quit(1)
		return

	var real_save_path: String = _save.get(&"save_path")
	var real_settings_path: String = _settings.get(&"settings_path")
	var real_settings: Dictionary = {}
	for property: StringName in [&"high_contrast_mode", &"font_scale", &"reduced_motion", &"color_blind_mode", &"graphics"]:
		real_settings[property] = _settings.get(property)
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"font_scale", 1.0)
	_settings.set(&"reduced_motion", false)
	_settings.set(&"color_blind_mode", &"off")
	_settings.set(&"graphics", &"full")
	_settings.set(&"play_data_asked", true)

	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)
	# The guard would switch to Light on a slow headless frame.
	var guard: Node = _main.get_node_or_null("GraphicsGuard")
	if guard != null:
		guard.set(&"watch_override", 0)

	for progress: bool in [false, true]:
		if progress:
			# Levels 1 and 11-45 (the first world's numbers, Task 6.1, for
			# spec 15.40's 1-36 and the old 1-11), so Play's subline names
			# level 46, "Double Time", the level it named before. The stars
			# follow the 55-level number, so the total is as before. (The
			# first stretch 2-10 is left without records.)
			for old: int in range(1, 37):
				var n: int = old if old == 1 else old + GameTypes.LEVEL_OFFSET_V5
				_save.call(&"record_result", n, 900, 2 + old % 2)
		for language: String in [I18n.ENGLISH, "he"]:
			_settings.call(&"set_language", language)
			await _frames(4)
			for touch: bool in [false, true]:
				KeyHints.touch_override = 1 if touch else 0
				(KeyHints.shared() as KeyHints).reset()
				for size: Vector2i in SIZES + PHONE_SIZES:
					if not _wanted(size) or (PHONE_SIZES.has(size) and not touch):
						continue
					root.size = size
					await _frames(4)
					for hc: bool in [false, true]:
						for scale: float in SCALES:
							await _state(size, scale, hc, language, touch, progress)

	_section_end()
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_settings.call(&"set_language", I18n.ENGLISH)
	await _frames(2)
	I18n.clear_cache()
	_main.queue_free()
	await _frames(2)
	for property: StringName in real_settings:
		_settings.set(property, real_settings[property])
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	_settings.call(&"flush")
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	for message: String in _catcher.messages:
		print("        error: %s" % message)
	print("")
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 98))


func _section_end() -> void:
	if not _print:
		return
	print("")
	print("--- measured (arrangement tier per size, font scale, contrast) ---")
	for line: String in _table:
		print(line)
	print("--- variants (states that differ from EXPECTED) ---")
	for line: String in _variant_table:
		print(line)


func _state(size: Vector2i, scale: float, hc: bool, language: String, touch: bool, progress: bool) -> void:
	_settings.set(&"high_contrast_mode", hc)
	_settings.set(&"font_scale", scale)
	_settings.emit_signal(&"setting_changed", &"high_contrast_mode", hc)
	_settings.emit_signal(&"setting_changed", &"font_scale", scale)
	await _frames(2)
	await _navigate(&"title")
	await _frames(2)
	var screen: Control = _screen()
	if screen == null or not screen.has_method(&"stage_view"):
		_check(false, "%dx%d: the title is open" % [size.x, size.y])
		return
	var picker: LanguagePicker = screen.get(&"language_picker") as LanguagePicker
	if picker != null and picker.is_open():
		picker.collapse(false)
		await _frames(2)
	var view_rect: Rect2 = root.get_visible_rect()
	var key: String = "%dx%d font %.1f%s" % [size.x, size.y, scale, " high contrast" if hc else ""]
	var where: String = "%s %s%s%s" % [key, language, " touch" if touch else "", " progress" if progress else ""]
	var arrangement: String = String(screen.get(&"fit_arrangement"))
	var tier: int = int(screen.get(&"fit_tier"))
	var measured: String = "%s %d" % [arrangement, tier]
	var size_key: String = "%dx%d font %.1f" % [size.x, size.y, scale]
	# A phone held sideways is touch only: its EXPECTED line is the touch state.
	var touch_variant: bool = touch and not PHONE_SIZES.has(size)
	var variant: String = ("he" if language != I18n.ENGLISH else "") + (" touch" if touch_variant else "") + ("" if progress else " fresh")
	var variant_key: String = "%s %s" % [size_key, variant.strip_edges()]
	if variant.is_empty() and not hc:
		_table.append("\t\"%s\": [\"%s\", %d],  # view %dx%d" % [size_key, arrangement, tier, int(view_rect.size.x), int(view_rect.size.y)])
	elif not variant.is_empty() and not hc and [arrangement, tier] != EXPECTED.get(size_key, []):
		_variant_table.append("\t\"%s\": [\"%s\", %d]," % [variant_key, arrangement, tier])
	var listed: bool = not variant.is_empty() and VARIANTS.has(variant_key)
	var pinned: Array = VARIANTS[variant_key] if listed else EXPECTED.get(size_key, [])
	_check(pinned == [arrangement, tier], "%s: arrangement %s (%s %s)" % [where, measured, "VARIANTS" if listed else "EXPECTED", str(pinned)])
	var levels: Control = screen.find_child("LevelSelectButton", true, false) as Control
	var stars: Control = screen.find_child("StarsRow", true, false) as Control
	_check(levels != null and stars != null and levels.visible == progress and stars.visible == progress, "%s: Levels and the stars are shown exactly with progress" % where)
	var subline: String = String(screen.call(&"play_subline"))
	_check(subline.begins_with(I18n.t("Level %d · %s").get_slice("%d", 0)) and subline.length() > 4, "%s: Play's subline names a level (%s)" % [where, subline])

	var upright: bool = UiStyle.portrait_form() or UiStyle.form() == UiStyle.FORM_SIDEWAYS
	_check(UiStyle.form() == UiStyle.FORM_SIDEWAYS or not PHONE_SIZES.has(size), "%s: a phone held sideways is the sideways form" % where)
	var scroll: ScrollContainer = screen.find_child("Scroll", true, false) as ScrollContainer
	var bar: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
	var overflow: float = (bar.max_value - bar.page) if bar != null else 999.0
	var may_scroll: bool = upright and scale > 1.0
	if not may_scroll:
		_check(overflow <= 0.5, "%s: fits without scrolling (overflow %.0f px)" % [where, overflow])
	# A page higher than its parts need stands lower than its scroll bar says
	# and jumps at the first swipe.
	var page: Control = screen.get(&"_frame") as Control
	var least: float = maxf(scroll.size.y, page.get_combined_minimum_size().y)
	_check(absf(page.size.y - least) <= 1.0, "%s: the page is as high as its parts need (%.0f of %.0f)" % [where, page.size.y, least])
	var wide: PackedStringArray = PackedStringArray()
	var small: PackedStringArray = PackedStringArray()
	var low: PackedStringArray = PackedStringArray()
	for node: Node in screen.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or control is ScrollBar:
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.position.x < view_rect.position.x - 0.5 or rect.end.x > view_rect.end.x + 0.5:
			wide.append(String(control.name))
		if control is Label and not (control as Label).text.is_empty() and control.get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
			small.append(String(control.name))
		if control is Button and (rect.size.y < UiStyle.SIZE_TARGET - 0.5 or (not may_scroll and not view_rect.grow(0.5).encloses(rect))):
			low.append("%s %s" % [control.name, str(rect)])
	_check(wide.is_empty(), "%s: nothing sticks out at the side %s" % [where, str(wide)])
	_check(small.is_empty(), "%s: no text under %d px %s" % [where, UiStyle.MIN_TEXT_PX, str(small)])
	_check(low.is_empty(), "%s: every button on screen and at least 44 px %s" % [where, str(low)])
	# A page that scrolls ends above its footer: the stars and the language
	# button never lie over Play, Levels or Settings (and take their touch).
	var over: PackedStringArray = PackedStringArray()
	var foot: Control = screen.find_child("Footer", true, false) as Control
	for node: Node in (screen.find_child("Column", true, false) as Control).find_children("*", "Control", true, false):
		var part: Control = node as Control
		if not part.is_visible_in_tree():
			continue
		var seen: Rect2 = part.get_global_rect().intersection(scroll.get_global_rect())
		for fixed: Control in [foot, picker]:
			if fixed != null and fixed.is_visible_in_tree() and seen.has_area() and fixed.get_global_rect().grow(-0.5).intersects(seen):
				over.append("%s over %s" % [fixed.name, part.name])
	_check(over.is_empty(), "%s: the footer lies over nothing of the page %s" % [where, str(over)])
	if overflow > 0.5:
		_check(scroll.size.y >= 2.0 * UiStyle.SIZE_TARGET, "%s: a page that scrolls shows two buttons' height (%.0f px)" % [where, scroll.size.y])

	var shown: bool = bool(screen.call(&"stage_shown"))
	_check(shown == (arrangement != "quiet"), "%s: the stage shows exactly in SIDE and TOP" % where)
	if not shown:
		return
	var view: TitleStageView = screen.call(&"stage_view") as TitleStageView
	var band: Rect2 = view.get_global_rect()
	_check(view_rect.grow(0.5).encloses(band) and band.size.x >= 1.0 and band.size.y >= 1.0, "%s: the band %s lies inside the window" % [where, str(band)])
	var column: Control = screen.find_child("Column", true, false) as Control
	var footer: Control = screen.find_child("Footer", true, false) as Control
	var apart: PackedStringArray = PackedStringArray()
	for part: Control in [column, footer]:
		if part != null and part.is_visible_in_tree() and part.get_global_rect().grow(-0.5).intersects(band):
			apart.append("%s %s" % [part.name, str(part.get_global_rect())])
	if picker != null and picker.get_global_rect().grow(-0.5).intersects(band):
		apart.append("folded LanguageBar %s" % str(picker.get_global_rect()))
	if picker != null:
		picker.open_row(false)
		await _frames(2)
		if picker.get_global_rect().grow(-0.5).intersects(band):
			apart.append("open LanguageBar %s" % str(picker.get_global_rect()))
		picker.collapse(false)
		await _frames(2)
	_check(apart.is_empty(), "%s: the band is apart from the column, the footer and the bar %s" % [where, str(apart)])
	_check_inside(view, band, view_rect, where)
	if hc:
		var off: PackedStringArray = PackedStringArray()
		var local: Rect2 = Rect2(Vector2.ZERO, view.size).grow(0.5)
		for bead: Dictionary in view.still_beads():
			var at: Vector2 = bead["at"]
			var r: float = float(bead["radius"])
			if not local.encloses(Rect2(at - Vector2(r, r), Vector2(2.0 * r, 2.0 * r))):
				off.append(str(at))
		_check(not view.still_beads().is_empty() and off.is_empty(), "%s: the still picture's beads lie inside the band %s" % [where, str(off)])
	elif language == I18n.ENGLISH and not touch and not progress:
		_play_cycle(screen, view, column, footer, where)


# The pills on the baseline inside the band and the window; the labels.
func _check_inside(view: TitleStageView, band: Rect2, view_rect: Rect2, where: String) -> void:
	var local: Rect2 = Rect2(Vector2.ZERO, view.size).grow(0.5)
	var wrong: PackedStringArray = PackedStringArray()
	for pill: OperatorView in view.pills():
		var rect: Rect2 = Rect2(pill.position, pill.size)
		if not local.encloses(rect) or absf(rect.get_center().y - view.baseline()) > 0.5 or not view_rect.grow(0.5).encloses(Rect2(band.position + rect.position, rect.size)):
			wrong.append("%d %s" % [pill.op_type, str(rect)])
	_check(view.pills().size() == 4 and wrong.is_empty(), "%s: four pills on the baseline inside the band %s" % [where, str(wrong)])
	var bad: PackedStringArray = PackedStringArray()
	var labels: Array[Dictionary] = view.labels()
	for i: int in labels.size():
		var plate: Rect2 = labels[i]["rect"]
		if int(labels[i]["px"]) < UiStyle.MIN_TEXT_PX or not local.encloses(plate):
			bad.append("%s %s px %d" % [labels[i]["text"], str(plate), int(labels[i]["px"])])
		if i > 0 and (labels[i - 1]["rect"] as Rect2).intersects(plate):
			bad.append("%s overlaps %s" % [labels[i]["text"], labels[i - 1]["text"]])
	_check(labels.size() == 4 and bad.is_empty(), "%s: four labels of at least 12 px inside the band, apart %s" % [where, str(bad)])


# One whole living cycle, stepped by hand: every bead's disc in the band.
func _play_cycle(screen: Control, view: TitleStageView, column: Control, footer: Control, where: String) -> void:
	view.self_clocked = false
	view.set_process(false)
	view.start(0, LookLevel.TITLE_LIVING)
	var made: TitleStage.Cycle = view.model().cycle()
	var local: Rect2 = Rect2(Vector2.ZERO, view.size).grow(0.5)
	var origin: Vector2 = view.get_global_rect().position
	var column_rect: Rect2 = column.get_global_rect() if column != null else Rect2()
	var footer_top: float = footer.get_global_rect().position.y if footer != null else INF
	var outside: PackedStringArray = PackedStringArray()
	var off_line: PackedStringArray = PackedStringArray()
	var seen: int = 0
	var frames: int = int(ceil((TitleStage.LEAD_SECONDS + made.duration + 0.5) / FRAME))
	for i: int in frames:
		view.step(FRAME)
		if view.played_index() != 0:
			continue
		for particle: Particle in view.spawner().all_particles():
			seen += 1
			var at: Vector2 = view.spawner().position + particle.position
			var r: float = Particle.radius_for(particle.density, view.cell()) * absf(particle.scale.x)
			var disc: Rect2 = Rect2(at - Vector2(r, r), Vector2(2.0 * r, 2.0 * r))
			if outside.size() < 4 and (not local.encloses(disc) or column_rect.grow(-0.5).intersects(Rect2(origin + disc.position, disc.size)) or origin.y + disc.end.y > footer_top + 0.5):
				outside.append("#%d %s r %.0f (cell %.0f, band %s, column %s, footer top %.0f)" % [particle.particle_id, str(at), r, view.cell(), str(view.get_global_rect()), str(column_rect), footer_top])
			if absf(at.y - view.baseline()) > 0.5 and off_line.size() < 4:
				off_line.append("#%d %s" % [particle.particle_id, str(at)])
	_check(seen > 0, "%s: a living cycle played" % where)
	_check(outside.is_empty(), "%s: every bead's disc stays inside the band, out of the column and above the footer %s" % [where, str(outside)])
	_check(off_line.is_empty(), "%s: every bead stays on the baseline %s" % [where, str(off_line)])
	view.self_clocked = true
	view.start(int(screen.get(&"stage_visit")), LookLevel.TITLE_LIVING)
