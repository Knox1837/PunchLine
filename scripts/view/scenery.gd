extends RefCounted
## The backdrop in layers of depth and a floor in perspective. Drawing only.

const FLOOR := 420.0     # where the fighters stand on screen
const HORIZON := 300.0   # where the floor meets the sky

## Screen x of something `depth` of the way from the horizon (0) to the fighters (1).
static func _x(x: float, depth: float, cam_x: float, zoom: float) -> float:
	return 450.0 + (x - cam_x) * depth * zoom

static func draw(ci: CanvasItem, st: Dictionary, cam_x: float, zoom: float, tick: int) -> void:
	var haze: Color = st.sky_bottom
	# Two mountain ranges: the farther one paler and slower.
	_range(ci, cam_x, zoom, 0.12, 190.0, 330.0, st.hills.lerp(haze, 0.6))
	_range(ci, cam_x, zoom, 0.3, 120.0, 250.0, st.hills.lerp(haze, 0.25))
	# The ground plane, darkening toward the viewer.
	for n in 12:
		var k := n / 11.0
		ci.draw_rect(Rect2(-20, HORIZON + n * 20.0, 940, 21), st.ground.lerp(haze, 0.45 * (1.0 - k)).darkened(0.25 * k))
	# Floor lines that run to the horizon, and ever wider-spaced cross lines.
	var line: Color = st.line
	for n in range(-14, 30):
		var x := n * 120.0
		ci.draw_line(Vector2(_x(x, 0.15, cam_x, zoom), HORIZON), Vector2(_x(x, 1.9, cam_x, zoom), 528), Color(line, 0.22), 1.5)
	for n in 7:
		var y := HORIZON + 4.0 * pow(1.75, n)
		ci.draw_line(Vector2(-20, y), Vector2(920, y), Color(line, 0.08 + 0.03 * n), 1.0 + n * 0.25)
	# Rock pillars standing on the floor at different depths.
	for p in [[-250.0, 0.4, 150.0], [100.0, 0.55, 110.0], [520.0, 0.35, 190.0], [830.0, 0.6, 90.0], [1150.0, 0.45, 160.0]]:
		_pillar(ci, st, _x(p[0], p[1], cam_x, zoom), p[1], p[2] * zoom)
	if st.scene == "snow":
		for n in 70:
			var x := fposmod(n * 709.0 + sin(tick * 0.02 + n) * 14.0 - tick * 0.3 - cam_x * 0.5, 940.0) - 20.0
			var y := fposmod(n * 319.0 + tick * (0.7 + (n % 5) * 0.25), 560.0) - 20.0
			ci.draw_circle(Vector2(x, y), 1.2 + (n % 3) * 0.6, Color(1, 1, 1, 0.75))

static func _range(ci: CanvasItem, cam_x: float, zoom: float, depth: float, low: float, high: float, color: Color) -> void:
	for n in range(-4, 12):
		var w := 190.0 + (n * n * 37) % 90
		var x := _x(n * 210.0 / (depth + 0.5), depth, cam_x, zoom)
		var h := low + fposmod(n * 0.618, 1.0) * (high - low) * 0.5
		var base := HORIZON + 2.0
		var peak := Vector2(x, base - h * 0.75)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.7, base), peak, Vector2(x + w * 0.7, base)]), color)
		# The shaded face gives each peak its volume.
		ci.draw_colored_polygon(PackedVector2Array([peak, Vector2(x + w * 0.7, base), Vector2(x + w * 0.15, base)]), color.darkened(0.2))

static func _pillar(ci: CanvasItem, st: Dictionary, x: float, depth: float, h: float) -> void:
	var y := HORIZON + (FLOOR - HORIZON) * depth * 0.8
	var w := 70.0 * depth
	var color: Color = st.hills.lerp(st.sky_bottom, 0.5 * (1.0 - depth))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x - w, y), Vector2(x, y + w * 0.3), Vector2(x + w * 2.2, y - w * 0.1), Vector2(x + w, y - w * 0.3)]), Color(0, 0, 0, 0.25))
	var top := y - h * depth * 1.6
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x - w, y), Vector2(x - w * 0.6, top), Vector2(x, top + w * 0.25), Vector2(x, y + w * 0.3)]), color.lightened(0.14))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y + w * 0.3), Vector2(x, top + w * 0.25), Vector2(x + w * 0.55, top - w * 0.1), Vector2(x + w, y)]), color.darkened(0.28))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.6, top), Vector2(x - w * 0.05, top - w * 0.35), Vector2(x + w * 0.55, top - w * 0.1), Vector2(x, top + w * 0.25)]), color.lightened(0.3))
