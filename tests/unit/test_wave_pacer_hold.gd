extends "res://tests/test_base.gd"
## WavePacer.hold_reason() for the two holds the board answers by method
## name (spec 15.36): the guide hold of the countdown step (guide_hold(),
## GameTypes.FIRST_COUNTDOWN_LEVEL since the first world, Part A) and the
## follow-me demo's hold while its animation plays (follow_hold(), amended
## 2026-12-11). The guide is asked first, a host without follow_hold() is
## never held by it, and the clock does not move while either holds. The
## hosts here are bare nodes outside the tree: no board, no HUD, no setting.

const WavePacer := preload("res://src/main/wave_pacer.gd")


class BareHost extends Node:
	pass


class GuideHost extends Node:
	var guide: bool = false

	func guide_hold() -> bool:
		return guide


class FollowHost extends Node:
	var guide: bool = false
	var follow: bool = false
	var tutorial: bool = false

	func guide_hold() -> bool:
		return guide

	func follow_hold() -> bool:
		return follow

	func is_tutorial_open() -> bool:
		return tutorial


func _pacer(host: Node) -> WavePacer:
	var pacer: WavePacer = WavePacer.new()
	pacer.attach(host, null, null)
	return pacer


func _free(pacer: WavePacer, host: Node) -> void:
	pacer.free()
	host.free()


func test_follow_hold_is_its_own_reason() -> void:
	assert_eq(WavePacer.HOLD_FOLLOW, &"follow")
	var host: FollowHost = FollowHost.new()
	var pacer: WavePacer = _pacer(host)
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_NONE, "nothing holds a quiet host")
	host.follow = true
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_FOLLOW, "the demo's animation holds the clock")
	host.follow = false
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_NONE, "and lets it go when it ends")
	_free(pacer, host)


func test_guide_is_asked_before_follow() -> void:
	var host: FollowHost = FollowHost.new()
	var pacer: WavePacer = _pacer(host)
	host.guide = true
	host.follow = true
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_GUIDE, "the countdown step keeps reporting the guide hold")
	host.guide = false
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_FOLLOW, "after the first placement the demo's hold shows")
	host.tutorial = true
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_TUTORIAL, "an open tutorial is named before the demo")
	_free(pacer, host)


func test_host_without_follow_hold_is_not_held() -> void:
	var bare: BareHost = BareHost.new()
	var bare_pacer: WavePacer = _pacer(bare)
	assert_eq(bare_pacer.hold_reason(), WavePacer.HOLD_NONE, "a host with neither method runs")
	_free(bare_pacer, bare)
	var host: GuideHost = GuideHost.new()
	var pacer: WavePacer = _pacer(host)
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_NONE, "a host with guide_hold() only runs")
	host.guide = true
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_GUIDE)
	_free(pacer, host)


func test_test_hold_still_comes_first() -> void:
	var host: FollowHost = FollowHost.new()
	var pacer: WavePacer = _pacer(host)
	host.follow = true
	pacer.hold_for_test = true
	assert_eq(pacer.hold_reason(), WavePacer.HOLD_TEST)
	_free(pacer, host)
