extends Control
## The play data questions (spec 15.21, 15.28 4.4) over the title screen,
## asked on the web version, in the Dark Stage look (entry menu, plan 1.6:
## the title's first slice of Dark Stage Phase 3). One card asks one of
## three questions (`mode`, one of the MODE_ constants):
##
##     const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
##     if PlayDataConsent.should_ask(): add_child(PlayDataConsent.new())
##
## A full-window overlay ("PlayDataConsent"): a scrim (scrim_color(): the
## calm.shade token, near-black at 0.86 so the title's stage shows faintly
## through it; opaque black in high contrast) that takes every pointer
## event, and a centred card "ConsentPanel" with no chamfer and no border
## (card_box(): UiStyle.calm_box(), the soft calm shade; in high contrast,
## where shade and scrim are both black, a flat box with a 2 px line.control
## edge) holding a title ("ConsentTitle", HEADER_LARGE, text.primary), the
## texts in a ScrollContainer "Body" (a column "BodyText" of "ConsentBody",
## "ConsentDetail" and the last line "ConsentLink", LINK_TEXT, each shown
## where the question has it; LABEL_BODY in stage.ink) and its buttons in
## one wrapping row ("Choices"): black-glass pills (UiStyle.BUTTON_GLASS)
## of the same kind and weight. None is styled as the main one: no filled
## pill on a card.
##
##   MODE_CHOICES "Help test <game>?", BODY, LINK_TEXT; from least to most data:
##     "NotNowButton"         "Not now"              -> stores only a count
##     "CountsOnlyButton"     "Level counts only"    -> share_play_data counts
##     "ShareResultsButton"   "Share results only"   -> anonymous
##     "ShareDetailedButton"  "Share detailed play"  -> detailed
##     Four buttons of one size (spec 15.37): upright they stack at the
##     panel's full width; in landscape each is as wide as the widest needs,
##     four, two or one to a row (_equal_widths()). Focus starts on "Not
##     now", which shares nothing, so a key pressed by habit right after the
##     dialog opens never opts in. Escape is "Not now" (not_now()). "Not now"
##     stores nothing but SettingsManager.play_data_not_now (say_not_now()):
##     sharing stays "off", play_data_asked stays false, the age and the
##     terms are not touched, nothing is queued or sent; the title asks again
##     on a later launch, never twice in one (asked_this_launch), and not
##     after NOT_NOW_MAX answers (then only Settings, Progress asks). Its
##     description says whether the question comes back (NOT_NOW_DESCRIPTIONS[0])
##     or not (NOT_NOW_DESCRIPTIONS[1], the last time). "Off" is not on the
##     card; it is a choice in Settings. Results only or Detailed while the
##     16-and-over answer is not
##     "Yes" turns the same card into the age question (below) and remembers
##     the choice: "Yes" stores the age and then that choice; "No" stores the
##     age and brings the four buttons back with the two disabled, focus on
##     "Not now". The reason is then a line of the card,
##     "ConsentDetail" (AGE_ONLY_NOTE: a touch player has no tooltip), and in
##     the announcement, which names the two choices left; each disabled
##     button has the tooltip AGE_ONLY, and its description is AGE_ONLY and
##     then what that level would send. With a stored "No" the card opens
##     that way.
##   MODE_AGE     AGE_QUESTION, no body; "AgeNoButton" "No" and
##     "AgeYesButton" "Yes"; focus on "No", Escape is "No" (answer_age()).
##     Asked of a player already at Results only or Detailed with no answer
##     (mode_to_ask()). "No" moves the player to Level counts only
##     (SettingsManager), PlayTelemetry deletes what this browser sent (the
##     "Delete my play data" path), and the card says both ("Play data:
##     Level counts only." then AGE_NO_DELETES). When the server does
##     not confirm that delete, AGE_DELETE_FAILED is said instead of AGE_NO_DELETES
##     (the request could not even start) or by the title screen when the
##     answer comes (title_screen.gd; the card is gone by then).
##     PlayTelemetry sends that delete again by itself.
##   MODE_TERMS   TERMS_TITLE, the body TERMS_BODY, then the whole Detailed
##     description (CHOICE_DESCRIPTIONS[2]) and LINK_TEXT; "KeepButton"
##     TERMS_KEEP (terms stay; focus here, Escape chooses it) and
##     "ShareNewButton" TERMS_SHARE (terms 2). Both store terms_seen 2, so it
##     is not asked again (answer_terms()).
## On every card the first button is the one that shares the least, and it
## has the focus; the announcements name the buttons in that order.
## Every answer of the three sharing choices stores play_data_terms and
## play_data_terms_seen = PlayReport.TERMS_VERSION before the level (so the
## sender knows the terms when the level changes) and play_data_asked; this
## card and Settings, Progress are the only places that store terms 2.
## The texts say what each level sends, field by field as play_report.gd
## sends them and the server stores them: level counts carry no number at
## all; results only carries no name (a random tester number) and is never
## linked; only detailed play is linked to a landing page sign-up made in
## this browser, when there is one (PlayTelemetry.try_link()).
## answer(choice), answer_age(ok) and answer_terms(share_new) are what the
## buttons do; Escape / back is cancel() (the least: see above).
## Each question announces itself (Shell.announce) and each button has an
## accessibility name and description. A card emits `answered(choice)` once
## (the level stored after it) and frees itself; the title then asks
## mode_to_ask() again and opens the next card (age first, then terms).
## Every text goes through I18n (spec 15.22); the game's title inside the
## question (title_text()) stays as it is.
##
## `mode` is read when the card enters the tree: MODE_NONE (the default)
## takes mode_to_ask(), and MODE_CHOICES when that is MODE_NONE (a test or a
## screenshot off the web). `age_for`, set before that, opens the choices
## card straight at its age question for that choice (a flip while it was
## open). view() is the question on screen now; focus_default() focuses its
## default button.
##
## should_ask(): mode_to_ask() is not MODE_NONE.
##
## mode_to_ask(settings = null) (spec 15.28, 4.4): which question the title
## should ask now, on `settings` (null: the SettingsManager autoload).
## MODE_NONE off the web; when never asked: MODE_NONE after NOT_NOW_MAX
## "Not now" answers, or once a card was shown this launch
## (asked_this_launch) after a "Not now", else MODE_CHOICES; MODE_AGE when
## sharing is "anonymous" or "detailed" and the 16-and-over answer is
## unknown; MODE_TERMS when sharing is "detailed" under terms below
## PlayReport.TERMS_VERSION and no terms question of that version was
## answered (play_data_terms_seen; so "Keep what I share now" is final);
## else MODE_NONE.
##
## FIT: the panel is at most PANEL_WIDTH x font scale wide (never wider than
## the window less the gutters), the text wraps and the buttons wrap onto
## more rows, so it fits 960x540 and 1280x720 at every font scale (0.8-2.0)
## with no page scroll (the body may scroll inside, below); buttons stay
## 44 px tall. The body text sits in a
## ScrollContainer named "Body" (no sideways scroll) as tall as the text,
## or as the window leaves once the title, the buttons, the gaps and the
## gutters have their room (spec 15.25: a phone held upright at font scale
## 2.0); then the body scrolls inside the panel and the title and the
## buttons stay on screen. Where the text fits it does not scroll and the
## panel looks as before: the age card everywhere, the choices at 1280x720
## at every font scale and at 960x540 up to font scale 1.0 (with the
## LINK_TEXT line their text scrolls at 960x540, font scale 2.0, and upright
## at 360x560 from font scale 1.0 in the longer languages). The terms card
## carries the whole Detailed text (spec 15.28, 4.4: the full text, not a
## summary) and scrolls from font scale 1.0 at 960x540 and upright, and from
## 1.5 at 1280x720. screens/shots.gd allows Body to scroll only there
## (card_may_scroll(): the terms card everywhere; the choices upright and at
## 960x540 above font scale 1.0; the age card never), and
## tests/ui/test_shell_smoke.gd checks that the age card and the choices at
## 1280x720, and at 960x540 up to font scale 1.0, do not scroll. PARAGRAPHS
## (audit design G9: the run-on text was a wall on a phone): the body shows
## one paragraph per sentence (paragraphs(): one for each answer, one on
## turning it off; the words are untouched) where the whole card then still
## fits; where it would have to scroll for that, the text runs on as one,
## so nothing is hidden or made smaller for it (grouped(), _fit_body()). The
## whole body is in the
## announcement, so a screen reader never needs to scroll it. Upright
## (UiStyle.portrait_form()) the buttons stack, each the panel's full
## width, and their text wraps instead of widening the panel. A wrapped
## button learns its height only after a sort, so a change of a button's
## minimum size fits the panel again (deferred, once per frame). When
## that leaves the body short of room (upright; or a translation longer
## than the English at font scale 2.0 on a 960x540 window), the title takes
## the smaller HEADER_SMALL style so the body gets more lines; on a compact
## landscape window the gutters and the panel's padding then shrink to
## TIGHT as well, and only upright may the body scroll after that. Upright
## the gutters above and below the panel and its padding shrink to TIGHT
## only when the body would get less than its least height (SIZE_TARGET)
## and the panel would be taller than the window; the title, the body and
## the buttons are then SPACE_1 apart too, and SPACE_1 is all that is left
## above and below the panel (the buttons keep their 44 px), and the
## buttons' text takes the caption step (BUTTON_SMALL_STEP) instead of the
## label step, still at least 12 px: the four stacked buttons of the choices
## card (spec 15.37) at 360x560 and font scale 2.0 would leave no room
## otherwise. The fit measures the buttons at the size the pass would give
## them (_measure_px) and sets the size only once it has chosen the pass
## (_apply_button_px()), so the two passes never undo each other.
## The gutters left and right of the panel never shrink upright: a dialog
## is at most the window - 32 wide there (spec 15.25).
## SIDEWAYS (spec 15.35, amended 2026-12-03: the phone held sideways,
## UiStyle.form() == FORM_SIDEWAYS, laid out at its own size, 280-390 px
## high): the buttons of every card are of one width, two to a row at
## least (all on one row when they fit unwrapped, or when each one's
## longest word fits a quarter and that one row is lower than the rows of
## two, _rows_height()), their text wrapping between words
## (_equal_widths() with `sideways`) at the caption step
## (BUTTON_SMALL_STEP). ONE FULL ROW (owner, 2026-12-04): what the player
## agrees to is never a sliver over the buttons. Body shows at least
## BODY_LINES (2) whole lines, and only whole lines, so no line is cut
## through its letters at the fold; when it would get less, the title takes
## one line, and when that is not enough the TIGHT pass
## runs as upright, `close` included, and there the buttons' text gets
## smaller (never under MIN_TEXT_PX) as far as each fits half the row on
## one line (_widest_button()). Body may then scroll (screens/shots.gd
## card_may_scroll()). A card with a text is up to PANEL_WIDTH_SIDEWAYS x
## font scale wide: longer lines, fewer of them.
## THINNER GUTTERS (upright and sideways, audit design G9): where the text
## would scroll although it has its least height, the gutters and the
## padding shrink to TIGHT when the whole text then shows (_fit()), so at
## font scale 1.0 the English question is whole on every phone.
## A wrapped button reports the height of its new width only later, so the
## fit works its height out itself (_button_height()); with the button's
## own, late answer the two fits (normal, TIGHT) would each undo the other
## without end.
##
## KEYBOARD: while Body is shorter than its text (body_scrolls()) it is a
## focus stop with the theme's ScrollContainer focus ring
## (draw_focus_border), before the buttons: Up and Shift+Tab from
## the first button reach it, Down and Tab from it reach the first
## button, and the ring closes from the last button to it. A focused Body
## scrolls one line with Up / Down, a page with Page Up / Page Down and to
## its ends with Home / End; Up at its top and Down at its end move the
## focus on instead. The focus still starts on the card's default button.
## Where the text fits, Body takes no focus and the ring is the buttons.

## The player answered (one of PlayReport.DETAIL_LEVELS: the level stored;
## "off" after "Not now").
signal answered(choice: StringName)

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Names := preload("res://src/systems/names.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const GiveWay := preload("res://src/ui/give_way.gd")
const I18n := preload("res://src/systems/i18n.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")

## The question; %s is the game's title (Names.GAME_TITLE, never translated).
const TITLE: String = "Help test %s?"
const BODY: String = "Level counts only: each finished level adds one to a shared tally (level, win or which loss, stars, first win, game version, day), with no number, so it cannot be traced to you. Results only adds scores, times and more, under a random number. Detailed adds everything you do on the board, with its time, linked to a sign-up. Turn it off in Settings, Progress."
## The last line of the choices and the terms card (and of the Settings row).
const LINK_TEXT: String = "Full details: equilibrium.solorpunk.com/#privacy"
## The age question (spec 15.28, 4.4).
const AGE_QUESTION: String = "Are you 16 or older?"
const AGE_YES: String = "Yes"
const AGE_NO: String = "No"
## On the two choices a "No" disables (and in Settings).
const AGE_ONLY: String = "For players aged 16 and over"
## The visible reason on the choices card after a "No" (and in the Settings
## row's help): a touch player has no tooltip.
const AGE_ONLY_NOTE: String = "Results only and Detailed are for players aged 16 and over."
## Said after "No" from a player who was at Results only or Detailed.
const AGE_NO_DELETES: String = "What this browser sent before is being deleted."
## Said when the server did not confirm the delete after such a "No" (it was
## not reached, or it refused).
const AGE_DELETE_FAILED: String = "The test server did not confirm the delete. The delete is tried again the next time you play."
## The terms card (the second question).
const TERMS_TITLE: String = "New in Detailed"
const TERMS_BODY: String = "New in Detailed: every action on the board with its time, and your language and display settings."
const TERMS_SHARE: String = "Share everything, with the new data"
const TERMS_KEEP: String = "Keep what I share now"
## The fourth button of the choices card (spec 15.37) and its descriptions:
## [0] while the question comes back, [1] on its last time
## (_not_now_description_index()).
const NOT_NOW: String = "Not now"
const NOT_NOW_DESCRIPTIONS: Array[String] = [
	"Shares nothing for now. The question comes back the next time you start the game, and you can choose at any time in Settings, Progress.",
	"Shares nothing. The question is not asked again; you can choose at any time in Settings, Progress.",
]
## After this many "Not now" answers the title no longer asks (see the header).
const NOT_NOW_MAX: int = Shell.SettingsScript.PLAY_DATA_NOT_NOW_MAX
const PANEL_WIDTH: float = 560.0
## Sideways a card with a text takes the width the phone has: every line it
## saves is a line that need not scroll.
const PANEL_WIDTH_SIDEWAYS: float = 760.0
## The gap between two paragraphs of the text, the first of these that lets
## the whole card fit (PARAGRAPHS in the header); 0 still starts each
## sentence on a line of its own.
const PARAGRAPH_GAPS: Array[int] = [UiStyle.SPACE_2, UiStyle.SPACE_1, 0]
## The gutters and the panel's padding where the normal ones would make the
## body scroll on a compact landscape window (FIT in the header).
const TIGHT: int = UiStyle.SPACE_2
## The text step of the buttons in the last, `close` fit (see FIT), and the
## step they have otherwise (BUTTON_GLASS's).
const BUTTON_SMALL_STEP: StringName = &"caption"
const BUTTON_STEP: StringName = &"label"
## Sideways: the least whole lines of text Body shows (ONE FULL ROW; what
## the player agrees to is never a sliver over four big buttons).
const BODY_LINES: int = 2

## The three sharing buttons' texts and descriptions, in CHOICES order (translated
## where they are shown).
const CHOICE_LABELS: Array[String] = ["Level counts only", "Share results only", "Share detailed play"]
const CHOICE_DESCRIPTIONS: Array[String] = [
	"Adds one to a shared tally for each level you finish: the level, win or which loss, stars, whether it is your first win there, the game version and the day. No number, nothing to trace back to you. Turn it off in Settings, Progress.",
	"Sends the level counts, plus each level's result (win or which loss, stars, score, chaos, particles lost), waves played, tries, hints, rewinds, times, when you finished, the game version and your browser type, under a random tester number. The server also keeps when that number first and last sent data. Never linked to a sign-up, not even if you pick Detailed later.",
	"Sends the level counts and the same as results only, plus what you placed on each wave and what each wave collected and lost, and everything you do on the board in each try: every operator you pick, let go of, place, move, turn or remove, every press on the board that does nothing, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, each hint you close, each replay you skip, each time you show or hide your mistakes, each time you open Settings and each change of language or of upright or landscape, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, the small layout, text size, whether the device is touch only, reduced motion and the timer setting. A try you leave for the menu is sent too. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use.",
]
## [node name, button text, choice, description]
const CHOICES: Array[Array] = [
	["CountsOnlyButton", CHOICE_LABELS[0], PlayReport.DETAIL_COUNTS, CHOICE_DESCRIPTIONS[0]],
	["ShareResultsButton", CHOICE_LABELS[1], PlayReport.DETAIL_ANONYMOUS, CHOICE_DESCRIPTIONS[1]],
	["ShareDetailedButton", CHOICE_LABELS[2], PlayReport.DETAIL_DETAILED, CHOICE_DESCRIPTIONS[2]],
]

## The questions mode_to_ask() can name (see the header).
const MODE_NONE: StringName = &""
const MODE_CHOICES: StringName = &"choices"
const MODE_AGE: StringName = &"age"
const MODE_TERMS: StringName = &"terms"

## True once a card was shown in this launch (see the header); never saved.
## A test puts it back to false.
static var asked_this_launch: bool = false

## The question this card asks (see the header); set before it enters the tree.
var mode: StringName = MODE_NONE
## The choice waiting for the age answer on the choices card (see the header).
var age_for: StringName = &""
## The buttons of the question on screen, in the order drawn.
var buttons: Array[Button] = []
var _view: StringName = MODE_NONE
var _panel: PanelContainer = null
var _column: VBoxContainer = null
var _title: Label = null
var _body: Label = null
var _detail: Label = null
var _link: Label = null
var _texts: VBoxContainer = null
var _body_scroll: ScrollContainer = null
var _row: HFlowContainer = null
var _done: bool = false
var _fit_queued: bool = false


## `text` cut after each sentence (a full stop and a space): a long text on
## what is sent is shown as one short paragraph per sentence, so what each
## answer sends stands on its own (audit design G9; Settings, Progress uses
## it too). The words, their order and every stop stay as they are: joined
## with a space the parts are `text` again.
static func paragraphs(text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var from: int = 0
	var at: int = text.find(". ")
	while at >= 0:
		out.append(text.substr(from, at + 1 - from))
		from = at + 2
		at = text.find(". ", from)
	if from < text.length():
		out.append(text.substr(from))
	return out


## True when a question should be asked now (see the header).
static func should_ask() -> bool:
	return mode_to_ask() != MODE_NONE


## The question to ask now, one of the MODE_ constants (see the header).
static func mode_to_ask(settings: Node = null) -> StringName:
	if not PlayTelemetry.is_web():
		return MODE_NONE
	var manager: Node = settings if settings != null else Shell.settings()
	if manager == null:
		return MODE_NONE
	if not bool(manager.get(&"play_data_asked")):
		var not_now: int = int(manager.get(&"play_data_not_now"))
		if not_now >= NOT_NOW_MAX or (asked_this_launch and not_now > 0):
			return MODE_NONE
		return MODE_CHOICES
	var share: StringName = StringName(str(manager.get(&"share_play_data")))
	if PlayReport.sends_attempts(share) and int(manager.get(&"play_data_age_ok")) == Shell.SettingsScript.AGE_UNKNOWN:
		return MODE_AGE
	if share == PlayReport.DETAIL_DETAILED and int(manager.get(&"play_data_terms")) < PlayReport.TERMS_VERSION \
			and int(manager.get(&"play_data_terms_seen")) < PlayReport.TERMS_VERSION:
		return MODE_TERMS
	return MODE_NONE


func _init() -> void:
	name = "PlayDataConsent"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	asked_this_launch = true
	if mode == MODE_NONE:
		mode = mode_to_ask()
	if mode == MODE_NONE:
		mode = MODE_CHOICES
	_build()
	resized.connect(_fit)
	var settings: Shell.SettingsScript = Shell.settings()
	if settings != null:
		settings.setting_changed.connect(_on_setting_changed)
	if mode == MODE_CHOICES and PlayReport.sends_attempts(age_for):
		_show_view(MODE_AGE)
	else:
		age_for = &""
		_show_view(mode)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), scrim_color())


## The scrim's colour: calm.shade (see the header).
static func scrim_color() -> Color:
	return UiStyle.color(&"calm.shade")


## The card's box with `pad` px inside its edge (see the header): the calm
## shade, or in high contrast (`hc`) a flat calm.shade box with a 2 px
## line.control edge, so the card is told from the black scrim by its edge.
static func card_box(pad: float) -> StyleBox:
	return card_box_for(pad, UiStyle.high_contrast())


## card_box() for a given contrast mode (tests).
static func card_box_for(pad: float, hc: bool) -> StyleBox:
	if not hc:
		return UiStyle.calm_box_for(pad, pad, false)
	var flat: StyleBoxFlat = StyleBoxFlat.new()
	flat.bg_color = UiStyle.color_for(&"calm.shade", true, UiStyle.color_blind_mode())
	flat.border_color = UiStyle.color_for(&"line.control", true, UiStyle.color_blind_mode())
	flat.set_border_width_all(UiStyle.BORDER_CONTROL)
	flat.set_content_margin_all(pad)
	return flat


## The question on screen now: MODE_CHOICES, MODE_AGE (also the choices
## card's own age question) or MODE_TERMS.
func view() -> StringName:
	return _view


## Stores `choice` (with the terms and that the question was answered) and
## closes; Results only or Detailed without a "Yes" to the age question asks
## it first (see the header).
func answer(choice: StringName) -> void:
	if _done:
		return
	if PlayReport.sends_attempts(choice) and _age() != Shell.SettingsScript.AGE_YES:
		age_for = choice
		_show_view(MODE_AGE)
		return
	_store(choice)
	_finish(choice, I18n.t("Play data: %s.") % _choice_text(choice))


## "Not now" (see MODE_CHOICES in the header): stores only the count and
## closes; sharing stays off.
func not_now() -> void:
	if _done:
		return
	say_not_now()
	_finish(PlayReport.DETAIL_OFF, I18n.t("Play data: %s.") % I18n.t("Off"))


## What "Not now" stores, on `settings` (null: the SettingsManager
## autoload): one more in play_data_not_now, nothing else; and the card was
## shown this launch.
static func say_not_now(settings: Node = null) -> void:
	asked_this_launch = true
	var manager: Node = settings if settings != null else Shell.settings()
	if manager != null:
		manager.call(&"note_not_now")


## The age question's answer (see MODE_AGE and MODE_CHOICES in the header).
func answer_age(ok: bool) -> void:
	if _done:
		return
	var settings: Shell.SettingsScript = Shell.settings()
	var was_sharing: bool = settings != null and PlayReport.sends_attempts(settings.share_play_data)
	if settings != null:
		settings.set_play_data_age_ok(ok)
	if age_for != &"":
		var choice: StringName = age_for
		age_for = &""
		if ok:
			_store(choice)
			_finish(choice, I18n.t("Play data: %s.") % _choice_text(choice))
		else:
			_show_view(MODE_CHOICES)
		return
	var level: StringName = settings.share_play_data if settings != null else PlayReport.DETAIL_COUNTS
	var text: String = I18n.t("Play data: %s.") % _choice_text(level)
	if not ok and was_sharing:
		text = "%s %s" % [text, I18n.t(AGE_DELETE_FAILED) if age_delete_failed_now(get_tree()) else I18n.t(AGE_NO_DELETES)]
	_finish(level, text)


## True when the delete a "No" just asked for is owed and no request for it
## is on its way: it could not be started (see MODE_AGE in the header).
static func age_delete_failed_now(tree: SceneTree) -> bool:
	if tree == null or not PlayTelemetry.is_web():
		return false
	var driver: PlayTelemetry = tree.get_first_node_in_group(PlayTelemetry.GROUP) as PlayTelemetry
	return driver != null and not driver.deletes_pending().is_empty() and not driver.is_busy(PlayTelemetry.KIND_DELETE)


## The terms card's answer: `share_new` stores the new terms; either way the
## question is not asked again.
func answer_terms(share_new: bool) -> void:
	if _done:
		return
	var settings: Shell.SettingsScript = Shell.settings()
	if settings != null:
		if share_new:
			settings.set_play_data_terms(PlayReport.TERMS_VERSION)
		settings.set_play_data_terms_seen(PlayReport.TERMS_VERSION)
	var level: StringName = settings.share_play_data if settings != null else PlayReport.DETAIL_DETAILED
	var label: String = I18n.t(TERMS_SHARE) if share_new else I18n.t(TERMS_KEEP)
	_finish(level, I18n.t("Play data: %s.") % label)


## Escape / back: the least data the question on screen offers.
func cancel() -> void:
	match _view:
		MODE_AGE:
			answer_age(false)
		MODE_TERMS:
			answer_terms(false)
		_:
			not_now()


func is_open() -> bool:
	return not _done and is_inside_tree()


## Focuses the default button of the question on screen (see the header).
func focus_default() -> void:
	var button: Button = _default_button()
	if button != null:
		Shell.focus_silently(button)


func _default_button() -> Button:
	if buttons.is_empty():
		return null
	# The least data is the first button of every card: "Not now", "No",
	# "Keep what I share now".
	return buttons[0]


func _store(choice: StringName) -> void:
	var settings: Shell.SettingsScript = Shell.settings()
	if settings == null:
		return
	settings.set_play_data_terms(PlayReport.TERMS_VERSION)
	settings.set_play_data_terms_seen(PlayReport.TERMS_VERSION)
	settings.set_share_play_data(choice)
	settings.set_play_data_asked(true)


func _finish(choice: StringName, text: String) -> void:
	_done = true
	Shell.announce(text)
	answered.emit(choice)
	queue_free()


func _age() -> int:
	var settings: Shell.SettingsScript = Shell.settings()
	return settings.play_data_age_ok if settings != null else Shell.SettingsScript.AGE_UNKNOWN


func _choice_text(choice: StringName) -> String:
	for i: int in CHOICES.size():
		if CHOICES[i][2] == choice:
			return I18n.t(CHOICE_LABELS[i])
	if choice == PlayReport.DETAIL_OFF:
		return I18n.t("Off")
	return str(choice)


## "Help test Equilibrium?" in the active language.
static func title_text() -> String:
	return I18n.t(TITLE) % Names.GAME_TITLE


func _build() -> void:
	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.name = "ConsentPanel"
	_panel.add_theme_stylebox_override(&"panel", card_box(float(UiStyle.SPACE_6)))
	center.add_child(_panel)

	_column = VBoxContainer.new()
	_column.name = "Column"
	_panel.add_child(_column)

	_title = Label.new()
	_title.name = "ConsentTitle"
	_title.theme_type_variation = UiStyle.HEADER_LARGE
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(_title)

	_body_scroll = ScrollContainer.new()
	_body_scroll.name = "Body"
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_scroll.focus_mode = Control.FOCUS_NONE
	_body_scroll.follow_focus = false
	_body_scroll.gui_input.connect(_on_body_input)
	_column.add_child(_body_scroll)
	_texts = VBoxContainer.new()
	_texts.name = "BodyText"
	_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.add_child(_texts)
	_body = _make_text("ConsentBody")
	_detail = _make_text("ConsentDetail")
	_link = _make_text("ConsentLink")

	_row = HFlowContainer.new()
	_row.name = "Choices"
	_column.add_child(_row)


func _make_text(node_name: String) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.theme_type_variation = UiStyle.LABEL_BODY
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texts.add_child(label)
	return label


## Puts the question `which` on the card: its title, texts and buttons;
## fits, focuses its default button and announces it.
func _show_view(which: StringName) -> void:
	_view = which
	var age_no: bool = _age() == Shell.SettingsScript.AGE_NO
	# An answer is one the player has read the question of.
	TapGuard.changed()
	# The old buttons stay in the tree until the end of the frame (the finger
	# that answered is still on one of them), hidden and under other names.
	for button: Button in buttons:
		button.name = "Old" + String(button.name)
		button.hide()
		button.queue_free()
	buttons.clear()
	_body.text = ""
	_detail.text = ""
	_link.text = ""
	_grouped = false
	var spoken: String = ""
	match which:
		MODE_AGE:
			_title.text = I18n.t(AGE_QUESTION)
			_add_button("AgeNoButton", I18n.t(AGE_NO), "", answer_age.bind(false))
			_add_button("AgeYesButton", I18n.t(AGE_YES), "", answer_age.bind(true))
			spoken = I18n.t("%s Two choices: %s, %s.") % [_title.text, I18n.t(AGE_NO), I18n.t(AGE_YES)]
		MODE_TERMS:
			_title.text = I18n.t(TERMS_TITLE)
			_body.text = I18n.t(TERMS_BODY)
			_detail.text = I18n.t(CHOICE_DESCRIPTIONS[2])
			_link.text = I18n.t(LINK_TEXT)
			_add_button("KeepButton", I18n.t(TERMS_KEEP), "", answer_terms.bind(false))
			_add_button("ShareNewButton", I18n.t(TERMS_SHARE), I18n.t(CHOICE_DESCRIPTIONS[2]), answer_terms.bind(true))
			spoken = I18n.t("%s %s Two choices: %s, %s.") % [_title.text, _body_spoken(), I18n.t(TERMS_KEEP), I18n.t(TERMS_SHARE)]
		_:
			_title.text = title_text()
			_body.text = I18n.t(BODY)
			_link.text = I18n.t(LINK_TEXT)
			if age_no:
				# On screen, not only in a tooltip (touch has none).
				_detail.text = I18n.t(AGE_ONLY_NOTE)
			_add_button("NotNowButton", I18n.t(NOT_NOW), I18n.t(NOT_NOW_DESCRIPTIONS[_not_now_description_index()]), not_now)
			for i: int in CHOICES.size():
				var entry: Array = CHOICES[i]
				var choice: StringName = entry[2]
				var button: Button = _add_button(str(entry[0]), I18n.t(CHOICE_LABELS[i]), I18n.t(CHOICE_DESCRIPTIONS[i]), answer.bind(choice))
				if age_no and PlayReport.sends_attempts(choice):
					button.disabled = true
					button.tooltip_text = I18n.t(AGE_ONLY)
					button.accessibility_description = "%s. %s" % [I18n.t(AGE_ONLY), I18n.t(CHOICE_DESCRIPTIONS[i])]
			if age_no:
				spoken = I18n.t("%s %s Two choices: %s, %s.") % [_title.text, _body_spoken(), I18n.t(NOT_NOW), I18n.t(CHOICE_LABELS[0])]
			else:
				spoken = I18n.t("%s %s Four choices: %s, %s, %s, %s.") % [_title.text, _body_spoken(), I18n.t(NOT_NOW),
					I18n.t(CHOICE_LABELS[0]), I18n.t(CHOICE_LABELS[1]), I18n.t(CHOICE_LABELS[2])]
	for label: Label in [_body, _detail, _link]:
		label.visible = not label.text.is_empty()
	_body_scroll.visible = not _body.text.is_empty()
	_body_scroll.accessibility_name = _body_spoken()
	_set_body_scrolls(false)
	_link_focus()
	_apply_look()
	_fit()
	focus_default()
	Shell.announce(spoken)


## The index in NOT_NOW_DESCRIPTIONS: 1 when this "Not now" would be the
## last one counted (see the header), else 0.
static func _not_now_description_index() -> int:
	var settings: Node = Shell.settings()
	var count: int = int(settings.get(&"play_data_not_now")) if settings != null else 0
	return 1 if count + 1 >= NOT_NOW_MAX else 0


## The card's texts as one, for screen readers.
func _body_spoken() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for label: Label in [_body, _detail, _link]:
		if not label.text.is_empty():
			parts.append(label.text.replace("\n", " "))
	return " ".join(parts)


## True while the texts stand in paragraphs (PARAGRAPHS in the header).
func grouped() -> bool:
	return _grouped


func _set_paragraph_gap(between: int) -> void:
	for label: Label in [_body, _detail]:
		if label.get_theme_constant(&"paragraph_spacing") != between:
			label.add_theme_constant_override(&"paragraph_spacing", between)


## Shows the body and the detail as paragraphs, or each as one running text.
func _group_texts(on: bool) -> void:
	if on == _grouped:
		return
	_grouped = on
	for label: Label in [_body, _detail]:
		label.text = "\n".join(paragraphs(label.text)) if on else label.text.replace("\n", " ")


func _add_button(node_name: String, text: String, description: String, action: Callable) -> Button:
	var button: Button = Shell.make_button(text, &"button", description)
	button.remove_meta(Shell.META_FONT)
	button.remove_meta(Shell.META_KIND)
	button.theme_type_variation = UiStyle.BUTTON_GLASS
	button.name = node_name
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON)
	button.pressed.connect(action)
	button.minimum_size_changed.connect(_queue_fit)
	_row.add_child(button)
	buttons.append(button)
	return button


## Focus stays among the buttons: arrows and Tab walk them in a ring.
## Up, Down, Tab and Shift+Tab follow the order of the buttons; Left and Right
## follow the drawing, so in a right-to-left language (the row is mirrored)
## Right still moves to the button drawn on the right (spec 15.22, as in
## Shell.link_row).
func _link_focus() -> void:
	var count: int = buttons.size()
	for i: int in count:
		var button: Button = buttons[i]
		var before: Button = buttons[(i - 1 + count) % count]
		var after: Button = buttons[(i + 1) % count]
		var rtl: bool = button.is_layout_rtl()
		# Up / Shift+Tab and Down / Tab: the ring, with Body before the first.
		var up: Control = before
		var down: Control = after
		if body_scrolls() and i == 0:
			up = _body_scroll
		if body_scrolls() and i == count - 1:
			down = _body_scroll
		for side: StringName in [&"focus_neighbor_top", &"focus_previous"]:
			button.set(side, button.get_path_to(up))
		for side: StringName in [&"focus_neighbor_bottom", &"focus_next"]:
			button.set(side, button.get_path_to(down))
		button.focus_neighbor_left = button.get_path_to(after if rtl else before)
		button.focus_neighbor_right = button.get_path_to(before if rtl else after)
	if _body_scroll != null:
		var first: NodePath = _body_scroll.get_path_to(buttons[0])
		var last: NodePath = _body_scroll.get_path_to(buttons[count - 1])
		for side: StringName in [&"focus_neighbor_top", &"focus_previous"]:
			_body_scroll.set(side, last)
		for side: StringName in [&"focus_neighbor_bottom", &"focus_next"]:
			_body_scroll.set(side, first)
		var here: NodePath = NodePath(".")
		_body_scroll.focus_neighbor_left = here
		_body_scroll.focus_neighbor_right = here


func _apply_look() -> void:
	Shell.style_tree(self)
	var ink: Color = UiStyle.color(&"stage.ink")
	for label: Label in [_body, _detail, _link]:
		label.add_theme_color_override(&"font_color", ink)
	queue_redraw()


## The height _fit_body() last found for Body (may be negative).
var _body_room_left: float = 0.0
## The texts stand in paragraphs now (_group_texts()).
var _grouped: bool = false
## The button text size the fit pass under way measures with (see FIT).
var _measure_px: int = 0


func _fit() -> void:
	if _panel == null:
		return
	var view: Vector2 = size if size.x > 0.0 else get_viewport_rect().size
	var compact: bool = UiStyle.is_compact(view)
	# Compact: a slimmer edge, so the full list of what is sent fits 960x540
	# at font scale 2.0 (spec 15.21).
	_fit_with(view, float(UiStyle.SPACE_4), UiStyle.SPACE_3 if compact else UiStyle.SPACE_6)
	var narrow: bool = UiStyle.portrait_form() or _sideways()
	var least: float = maxf(float(UiStyle.SIZE_TARGET), float(BODY_LINES) * _body_line()) if _sideways() else float(UiStyle.SIZE_TARGET)
	var short: bool = _body_room_left < least if narrow else body_scrolls() and compact
	if short:
		# A long translation at font scale 2.0: on a 960x540 window the body
		# is one line short, and upright (360x560) the title and the four
		# stacked buttons leave it less than its least height; sideways the
		# window is short. The gutters and the panel's edge give way (TIGHT).
		_fit_with(view, float(TIGHT), TIGHT, narrow)
	elif narrow and body_scrolls():
		# A line or two is under the fold: thinner gutters, only when the
		# whole text then shows.
		_fit_with(view, float(TIGHT), TIGHT)
		if body_scrolls():
			_fit_with(view, float(UiStyle.SPACE_4), UiStyle.SPACE_3)
	_apply_button_px(_measure_px)
	queue_redraw()


## Gives every button the text size `px`, only where it differs (a change
## refits, through minimum_size_changed; the same size changes nothing).
func _apply_button_px(px: int) -> void:
	for button: Button in buttons:
		if button.get_theme_font_size(&"font_size") != px:
			button.add_theme_font_size_override(&"font_size", px)


## _fit() with `gutter` px between the panel and the window and `pad` px
## inside the panel's edge; `close` puts the title, the body and the stacked
## buttons SPACE_1 apart (upright, when nothing else is left to give).
## Upright the gutters at the sides stay SPACE_4 whatever `gutter` is, so
## the panel is never wider than the window - 32 (spec 15.25).
func _fit_with(view: Vector2, gutter: float, pad: int, close: bool = false) -> void:
	var compact: bool = UiStyle.is_compact(view)
	# Sideways the buttons take the caption step at once: the window is
	# short, and every line they save is a line of the text (BODY_LINES).
	_measure_px = UiStyle.type_px(BUTTON_SMALL_STEP if close or _sideways() else BUTTON_STEP)
	var side: float = maxf(gutter, float(UiStyle.SPACE_4)) if UiStyle.portrait_form() else gutter
	var most: float = PANEL_WIDTH_SIDEWAYS if _sideways() and _body_scroll.visible else PANEL_WIDTH
	var width: float = minf(float(UiStyle.px(int(most))), view.x - side * 2.0)
	_column.add_theme_constant_override(&"separation", UiStyle.SPACE_1 if close else (UiStyle.SPACE_2 if compact else UiStyle.SPACE_3))
	_row.add_theme_constant_override(&"h_separation", UiStyle.SPACE_2)
	_row.add_theme_constant_override(&"v_separation", UiStyle.SPACE_1 if close else UiStyle.SPACE_2)
	var inner: float = maxf(width - float(pad) * 2.0, 120.0)
	if UiStyle.portrait_form():
		# Upright the buttons stack, full width, and their text wraps.
		for button: Button in buttons:
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size = Vector2(inner, UiStyle.SIZE_BUTTON)
			button.size = Vector2(inner, button.size.y)
	elif _sideways():
		if close:
			# Still short of BODY_LINES: the buttons' text gets smaller, never
			# under MIN_TEXT_PX, as far as each fits half the row unwrapped,
			# so no button takes a second line from the text.
			var half: float = floorf((inner - float(_row.get_theme_constant(&"h_separation"))) / 2.0)
			while _measure_px > UiStyle.MIN_TEXT_PX and _widest_button() > half + 0.5:
				_measure_px -= 1
		_equal_widths(inner, true)
	elif _view == MODE_CHOICES:
		_equal_widths(inner)
	_title.custom_minimum_size = Vector2(inner, 0.0)
	_set_text_width(inner)
	# Above and below, a panel that is `close` keeps only SPACE_1 of gutter.
	_fit_body(view, inner, float(pad), float(_column.get_theme_constant(&"separation")), float(UiStyle.SPACE_1) if close else gutter)
	_panel.add_theme_stylebox_override(&"panel", card_box(float(pad)))


## True in the sideways phone form (SIDEWAYS in FIT).
static func _sideways() -> bool:
	return UiStyle.form() == UiStyle.FORM_SIDEWAYS


## Landscape, the choices card: its four buttons of one size (spec 15.37),
## each as wide as the widest text needs, four, two or one to a row of
## `inner` px; the rest of the row is shared out evenly (expand). One to a
## row wraps its text only when even that is too narrow. Changes a button
## only when its value changes, so a fit that changes nothing settles.
## `sideways` (any card): never fewer than two to a row (one when the card
## has one button), the text wrapping when the width is too narrow for it.
func _equal_widths(inner: float, sideways: bool = false) -> void:
	var gap: float = float(_row.get_theme_constant(&"h_separation"))
	var widest: float = float(UiStyle.SIZE_TARGET)
	for button: Button in buttons:
		widest = maxf(widest, _button_width(button))
	var count: int = buttons.size()
	var per_row: int = 1
	for fits: int in [count, 2]:
		if fits > 1 and widest * float(fits) + gap * float(fits - 1) <= inner + 0.5:
			per_row = fits
			break
	if sideways:
		per_row = maxi(per_row, mini(count, 2))
		# All on one row when each button's longest word fits its share and
		# that row is lower than the rows of two: every line the buttons
		# save is a line of the text (BODY_LINES).
		var share: float = floorf((inner - gap * float(count - 1)) / float(count))
		var words_fit: bool = true
		for button: Button in buttons:
			words_fit = words_fit and _longest_word_width(button) <= share + 0.5
		if words_fit and per_row < count and _rows_height(count, inner) < _rows_height(per_row, inner) - 0.5:
			per_row = count
	var width: float = floorf((inner - gap * float(per_row - 1)) / float(per_row))
	var wrap: TextServer.AutowrapMode = TextServer.AUTOWRAP_WORD_SMART if widest > (width if sideways else inner) + 0.5 else TextServer.AUTOWRAP_OFF
	for button: Button in buttons:
		if button.autowrap_mode != wrap:
			button.autowrap_mode = wrap
		var wanted: Vector2 = Vector2(width, UiStyle.SIZE_BUTTON)
		if button.custom_minimum_size != wanted:
			button.custom_minimum_size = wanted


## The widest button text on one line at the fit's text size.
func _widest_button() -> float:
	var widest: float = 0.0
	for button: Button in buttons:
		widest = maxf(widest, _button_width(button))
	return widest


## Sideways: the height of the buttons `per_row` to a row of `inner` px,
## each of one width, their text wrapping where it is wider.
func _rows_height(per_row: int, inner: float) -> float:
	var gap: float = float(_row.get_theme_constant(&"h_separation"))
	var v_gap: float = float(_row.get_theme_constant(&"v_separation"))
	var width: float = floorf((inner - gap * float(per_row - 1)) / float(per_row))
	var total: float = 0.0
	var line: float = 0.0
	for i: int in buttons.size():
		var button: Button = buttons[i]
		var tall: float = float(UiStyle.SIZE_BUTTON)
		if _button_width(button) > width + 0.5:
			tall = maxf(tall, _button_height(button, width))
		line = maxf(line, tall)
		if i % per_row == per_row - 1 or i == buttons.size() - 1:
			total += line + (v_gap if total > 0.0 else 0.0)
			line = 0.0
	return total


## The width the longest word of a button's text needs at the fit's text
## size, with its widest box's edges.
func _longest_word_width(button: Button) -> float:
	var edge: Vector2 = Vector2.ZERO
	for box_name: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var box: StyleBox = button.get_theme_stylebox(box_name)
		if box != null:
			edge = edge.max(box.get_minimum_size())
	var font: Font = button.get_theme_font(&"font")
	var widest: float = 0.0
	for word: String in button.atr(button.text).split(" ", false):
		widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _measure_px).x)
	return ceilf(widest) + edge.x


## The width a button's text needs on one line at the fit's text size, with
## its widest box's edges (as Button measures it; not get_minimum_size(),
## which follows autowrap).
func _button_width(button: Button) -> float:
	var edge: Vector2 = Vector2.ZERO
	for box_name: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var box: StyleBox = button.get_theme_stylebox(box_name)
		if box != null:
			edge = edge.max(box.get_minimum_size())
	var font: Font = button.get_theme_font(&"font")
	var text_width: float = font.get_string_size(button.atr(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _measure_px).x
	return ceilf(text_width) + edge.x


## A wrapped button knows its height only after its first sort at its new
## width: fit again once then (deferred, at most once per frame; a fit that
## changes nothing changes no minimum, so this settles).
func _queue_fit() -> void:
	if _fit_queued:
		return
	_fit_queued = true
	_run_queued_fit.call_deferred()


func _run_queued_fit() -> void:
	_fit_queued = false
	_fit()


## Gives Body the body text's height at `inner` px wide, or the height the
## window leaves (see FIT in the header); when it must scroll, the text
## gives the scroll bar its width.
func _fit_body(view: Vector2, inner: float, pad: float, gap: float, gutter: float) -> void:
	_title.size = Vector2(inner, _title.size.y)
	_title.theme_type_variation = UiStyle.HEADER_LARGE
	_title.remove_theme_font_size_override(&"font_size")
	var room: float = _body_room(view, inner, pad, gap, gutter)
	# In paragraphs where they fit (PARAGRAPHS), else as one running text.
	_group_texts(true)
	_set_text_width(inner)
	var need: float = 0.0
	for between: int in PARAGRAPH_GAPS:
		_set_paragraph_gap(between)
		need = _texts_height()
		if need <= room:
			break
	if need > room:
		_group_texts(false)
		_set_text_width(inner)
		need = _texts_height()
	if need > room:
		# Short of room (upright, or a long translation at font scale 2.0
		# on a 960x540 window): a smaller title gives the body lines.
		_title.theme_type_variation = UiStyle.HEADER_SMALL
		room = _body_room(view, inner, pad, gap, gutter)
		if _sideways() and room < float(BODY_LINES) * _body_line():
			# Still less than BODY_LINES (a long title at font scale 2.0 on
			# the smallest phone): the title on one line, or the buttons
			# would be cut at the bottom.
			_title.add_theme_font_size_override(&"font_size", GiveWay.fit_px(_title.get_theme_font(&"font"), _title.text, _title.get_theme_font_size(&"font_size"), inner))
			room = _body_room(view, inner, pad, gap, gutter)
	_body_room_left = room
	var scrolls: bool = need > room
	if scrolls:
		var bar_width: float = _body_scroll.get_v_scroll_bar().get_combined_minimum_size().x
		_set_text_width(maxf(inner - bar_width, 60.0))
		need = _texts_height()
	var shown: float = maxf(minf(need, room), UiStyle.SIZE_TARGET)
	if scrolls and _sideways():
		# BODY_LINES whole lines at least, and only whole lines: the text is
		# never cut through its letters at the fold.
		var line: float = _body_line()
		shown = maxf(float(BODY_LINES), floorf((room + 0.5) / line)) * line
	_body_scroll.custom_minimum_size = Vector2(0.0, shown)
	_set_body_scrolls(scrolls)
	# Room to spare: the title, the text and the buttons stand further apart,
	# so the ring of the focused first button is clear of the text's last line.
	if _body_scroll.visible and room - shown >= 2.0 * float(UiStyle.SPACE_4):
		_column.add_theme_constant_override(&"separation", int(gap) + UiStyle.SPACE_4)
	# _set_text_width() keeps each label's height of its last width, which
	# can be taller than the text now needs: the column gives them their
	# own heights again, so no text's box lies over the next one.
	_texts.queue_sort()


## Gives each text of Body the width `width` (its height follows).
func _set_text_width(width: float) -> void:
	for label: Label in [_body, _detail, _link]:
		label.custom_minimum_size = Vector2(width, 0.0)
		label.size = Vector2(width, label.size.y)


## The height of one line of Body's text.
func _body_line() -> float:
	var font: Font = _body.get_theme_font(&"font")
	var px: int = _body.get_theme_font_size(&"font_size")
	return (font.get_height(px) if font != null else float(px)) + float(_body.get_theme_constant(&"line_spacing"))


## The height of Body's shown texts and the gaps between them.
func _texts_height() -> float:
	if not _body_scroll.visible:
		return 0.0
	var gap: float = float(_texts.get_theme_constant(&"separation"))
	var total: float = 0.0
	var count: int = 0
	for label: Label in [_body, _detail, _link]:
		if label.visible:
			total += _wrapped_height(label)
			count += 1
	return total + gap * float(maxi(count - 1, 0))


## The height left for Body once the title, the buttons, the gaps, the
## panel's padding and the gutters have theirs.
func _body_room(view: Vector2, inner: float, pad: float, gap: float, gutter: float) -> float:
	var title_h: float = _wrapped_height(_title)
	return view.y - gutter * 2.0 - pad * 2.0 - title_h - _choices_height(inner) - gap * 2.0


## True while Body is shorter than its text: it then takes the focus (see
## KEYBOARD in the header).
func body_scrolls() -> bool:
	return _body_scroll != null and _body_scroll.focus_mode != Control.FOCUS_NONE


## Makes Body a focus stop with a focus ring while it scrolls, before the
## buttons in the Tab and Up/Down order, or takes it out of the order.
func _set_body_scrolls(scrolls: bool) -> void:
	if scrolls == body_scrolls():
		return
	var focused: bool = _body_scroll.has_focus()
	_body_scroll.focus_mode = Control.FOCUS_ALL if scrolls else Control.FOCUS_NONE
	_body_scroll.draw_focus_border = scrolls
	_link_focus()
	if focused and not scrolls:
		focus_default()


## Up / Down (and Page Up / Page Down, Home / End) scroll a focused Body;
## Up at the top and Down at the end leave it as focus moves do (the last
## and the first button).
func _on_body_input(event: InputEvent) -> void:
	if not body_scrolls() or not event.is_pressed():
		return
	var bar: VScrollBar = _body_scroll.get_v_scroll_bar()
	var end: int = int(maxf(bar.max_value - bar.page, 0.0))
	var at: int = _body_scroll.scroll_vertical
	var line: int = maxi(_body.get_line_height(), 1)
	var page: int = maxi(int(_body_scroll.size.y) - line, line)
	var to: int = at
	if event.is_action(&"ui_down", true) and at < end:
		to = at + line
	elif event.is_action(&"ui_up", true) and at > 0:
		to = at - line
	elif event.is_action(&"ui_page_down", true):
		to = at + page
	elif event.is_action(&"ui_page_up", true):
		to = at - page
	elif event.is_action(&"ui_end", true):
		to = end
	elif event.is_action(&"ui_home", true):
		to = 0
	else:
		return
	_body_scroll.scroll_vertical = clampi(to, 0, end)
	_body_scroll.accept_event()


## The height `label` needs at its current width. Not
## get_combined_minimum_size(): the Control caches that, and before the
## first sort the cache can still hold the height of a narrower width.
static func _wrapped_height(label: Control) -> float:
	return maxf(label.get_minimum_size().y, label.custom_minimum_size.y)


## The height of the buttons wrapped into rows `inner` px wide (as the
## HFlowContainer lays them out).
func _choices_height(inner: float) -> float:
	var h_gap: float = float(_row.get_theme_constant(&"h_separation"))
	var v_gap: float = float(_row.get_theme_constant(&"v_separation"))
	var lines: int = 0
	var line_width: float = 0.0
	var line_height: float = 0.0
	var total: float = 0.0
	for button: Button in buttons:
		var size_of: Vector2 = button.get_minimum_size().max(button.custom_minimum_size)
		if button.autowrap_mode != TextServer.AUTOWRAP_OFF:
			# A wrapped button of a set width (sideways, _equal_widths())
			# wraps at that width, else at the whole row's.
			var wrap_at: float = button.custom_minimum_size.x if button.custom_minimum_size.x >= 1.0 else inner
			size_of = Vector2(wrap_at, _button_height(button, wrap_at))
		if lines == 0 or line_width + h_gap + size_of.x > inner + 0.5:
			if lines > 0:
				total += line_height + v_gap
			lines += 1
			line_width = size_of.x
			line_height = size_of.y
		else:
			line_width += h_gap + size_of.x
			line_height = maxf(line_height, size_of.y)
	return total + line_height


## The height a button whose text wraps takes at `width` px, worked out as
## Button does it (its text wrapped inside its widest box), at the fit's
## text size. The button's own get_minimum_size() still gives the height of
## its last width and size until it is shaped again, after the fit.
func _button_height(button: Button, width: float) -> float:
	var edge: Vector2 = Vector2.ZERO
	for box_name: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var box: StyleBox = button.get_theme_stylebox(box_name)
		if box != null:
			edge = edge.max(box.get_minimum_size())
	var text: String = button.atr(button.text)
	var lines: TextParagraph = TextParagraph.new()
	lines.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	lines.width = maxf(width - edge.x, 1.0)
	lines.add_string(text, button.get_theme_font(&"font"), _measure_px, button.language)
	return maxf(ceilf(lines.get_size().y) + edge.y, button.custom_minimum_size.y)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"share_play_data" or String(key).begins_with("play_data") or key == &"tester_id":
		return
	_apply_look()
	_fit.call_deferred()
