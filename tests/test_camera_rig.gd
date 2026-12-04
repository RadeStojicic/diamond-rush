extends TestCase
## Camera maths at the logical view sizes the canvas_items + expand stretch produces.

const VIEW_16_9 := Vector2(1280, 720)     # 1080p, 1440p, 4K
const VIEW_1366 := Vector2(1280.6, 720)   # 1366×768
const VIEW_21_9 := Vector2(1706.7, 720)   # 2560×1080
const BIG_LEVEL := Vector2(56, 36) * 48
const SMALL_LEVEL := Vector2(12, 12) * 48


func test_small_level_is_centred() -> void:
	for view: Vector2 in [VIEW_16_9, VIEW_1366, VIEW_21_9]:
		for c: Vector2 in [Vector2.ZERO, Vector2(9999, -50)]:
			assert_eq(CameraRig.clamp_center(c, view, SMALL_LEVEL), SMALL_LEVEL * 0.5, "view %s" % view)


func test_big_level_view_never_leaves_the_level() -> void:
	for view: Vector2 in [VIEW_16_9, VIEW_1366, VIEW_21_9]:
		var top_left := CameraRig.clamp_center(Vector2(-500, -500), view, BIG_LEVEL)
		assert_eq(top_left, view * 0.5, "top-left corner, view %s" % view)
		var bottom_right := CameraRig.clamp_center(Vector2(99999, 99999), view, BIG_LEVEL)
		assert_eq(bottom_right, BIG_LEVEL - view * 0.5, "bottom-right corner, view %s" % view)
		var middle := Vector2(1300, 900)
		assert_eq(CameraRig.clamp_center(middle, view, BIG_LEVEL), middle, "inside stays, view %s" % view)


func test_mixed_axis_wide_but_short_level() -> void:
	var level := Vector2(56, 12) * 48  # wider than the view, shorter than it
	var c := CameraRig.clamp_center(Vector2(100, 100), VIEW_16_9, level)
	assert_eq(c, Vector2(640, level.y * 0.5), "x clamped, y centred")


func test_dead_zone_follow() -> void:
	var center := Vector2(1000, 600)
	var dz := Vector2(0.2, 0.2)  # half dead zone = 128 × 72 px
	assert_eq(CameraRig.follow(center, Vector2(1100, 650), VIEW_16_9, dz), center, "inside dead zone: no move")
	assert_eq(CameraRig.follow(center, Vector2(1200, 600), VIEW_16_9, dz), Vector2(1072, 600), "moves just enough right")
	assert_eq(CameraRig.follow(center, Vector2(1000, 400), VIEW_16_9, dz), Vector2(1000, 472), "moves just enough up")
