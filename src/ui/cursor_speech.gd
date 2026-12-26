extends RefCounted
## CURSOR SPEECH: what the board says when the keyboard cursor moves between
## cells, on the web only.
##
##     const CursorSpeech := preload("res://src/ui/cursor_speech.gd")
##     var speech: CursorSpeech = CursorSpeech.new()
##     # a cell took the focus from the player (not a silent focus move):
##     if CursorSpeech.on_web() and speech.moved():
##         announce(CursorSpeech.line_for(cell.accessibility_name, notes))
##     # every frame (the line is read then, so it is the cell's text now):
##     if speech.step(delta):
##         announce(CursorSpeech.line_for(cursor_cell.accessibility_name, notes))
##     # the game announced another line: speech.heard()
##     # the focus left the board, or moved silently: speech.cancel()
##
## WHY: godot-aria (aria_support.gd) mirrors only Button, Range and Label as
## HTML elements. A GridCell is a plain Control, so on the web nothing
## reaches the page when the cursor moves, and a browser screen reader says
## nothing. On the desktop Godot's own accessibility layer reads the focused
## cell's accessibility_name itself: on_web() is false there, so the board
## never says it twice.
##
## THE SETTLE: godot-aria's live region (reannounce) adds one HTML element
## per line, so a held arrow key would add one per key repeat. The first
## move after SETTLE_SEC without a move is spoken at once (one press answers
## with no delay); a move within SETTLE_SEC of the last waits, and only the
## cell where the cursor settles is spoken, SETTLE_SEC after the last move.
## A held arrow says its first cell and its last.
##
## A line the game announces while a cell waits takes its place (heard()):
## the web's live region has no queue, and that line (a placement, a
## refusal) is newer than where the cursor went. heard() does not restart
## the settle. cancel() drops a waiting line. A line that would be nothing
## without the cell ("Move to a piece first, then press X.") asks waits() and
## has the cell said before it.
##
## THE LINE (line_for()): the cell's accessibility_name, the same text the
## desktop reads, and its Retry-with-notes notes after it ("<name>: <notes>"),
## one line, where the desktop announces "<where>: <notes>" on its own.
##
## Pure: no tree, no text of its own (nothing to translate), no clock but
## the deltas given to step(). Tests force the web with `web_override`.

## Seconds without a cursor move after which the cursor has settled.
const SETTLE_SEC: float = 0.25

## 1 = behave as on the web, 0 = as off it, -1 = ask the platform (tests).
static var web_override: int = -1

## A move waits to be spoken.
var _pending: bool = false
## Seconds since the last move (SETTLE_SEC at the start: the first move
## is spoken at once).
var _quiet: float = SETTLE_SEC


## True on the web version, or when `web_override` says so.
static func on_web() -> bool:
	if web_override >= 0:
		return web_override == 1
	return OS.has_feature("web")


## What a cursor move onto a cell says: its name, its notes after it (a name
## that ends in a full stop, a ready Observer's, has them as the next
## sentence); "" for a cell with no name.
static func line_for(cell_name: String, notes: String) -> String:
	var name_text: String = cell_name.strip_edges()
	if name_text.is_empty():
		return ""
	var note_text: String = notes.strip_edges()
	if note_text.is_empty():
		return name_text
	return ("%s %s" if name_text.ends_with(".") else "%s: %s") % [name_text, note_text]


## What a look at a cell says (Confirm on one it cannot act on, a hold): its
## name and then its description, as sentences; "" for a cell with no name.
static func look_for(cell_name: String, description: String) -> String:
	var name_text: String = cell_name.strip_edges()
	if name_text.is_empty():
		return ""
	return ("%s. %s" % [name_text.trim_suffix("."), description.strip_edges()]).strip_edges()


## The cursor moved onto a cell. True: say its line now; false: it waits
## for the cursor to settle (step()).
func moved() -> bool:
	var now: bool = _quiet >= SETTLE_SEC
	_pending = not now
	_quiet = 0.0
	return now


## Moves the clock on. True once, when a waiting move has settled: say the
## cursor cell's line now.
func step(delta: float) -> bool:
	_quiet += maxf(delta, 0.0)
	if _pending and _quiet >= SETTLE_SEC:
		_pending = false
		return true
	return false


## True while a cell the cursor went to has not been said yet.
func waits() -> bool:
	return _pending


## The game announced another line: it takes a waiting line's place.
func heard() -> void:
	_pending = false


## Drops a waiting line (the focus left the board or moved silently).
func cancel() -> void:
	_pending = false
