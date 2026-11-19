extends RefCounted
## WebValue: reading a value that JavaScriptBridge.eval() returned.
##
## On the web export, eval() returns a JavaScript boolean as an INT (1 or 0),
## not as a bool (checked in Godot 4.6.2: `true` arrives as TYPE_INT). A type
## test for bool on such an answer is therefore always false on the web,
## which silently turned off every browser check that used it (touch phone
## detection, prefers-reduced-motion, prefers-contrast, navigator.vibrate,
## and the play data sender's "request started"). Always read an eval()
## answer that should be true or false with `WebValue.truthy()`.
##
## Pure and static; no page needed, so it is unit-tested headless
## (tests/unit/test_web_value.gd, which also fails a script under src/ that
## type-tests an eval() answer for bool).


## True for a JavaScript `true` as eval() returns it: the bool true or a
## non-zero int. False for everything else: false, 0, null (no page or an
## error), strings, floats and objects.
static func truthy(value: Variant) -> bool:
	if value is bool:
		return value
	if value is int:
		return value != 0
	return false
