class_name OceanView
extends Control

## Анимированный океан в экранных координатах: волны и пенный прибой.

var dark_mode: bool = false
var time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	var pal: Dictionary = WorldData.palette(dark_mode)
	var ocean: Color = pal["ocean"]
	var deep: Color = pal["ocean_deep"]
	var wave_col: Color = pal["wave"]
	var foam_col: Color = pal["foam"]
	var w: float = maxf(size.x, 320.0)
	var h: float = maxf(size.y, 240.0)
	draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), ocean)
	var band_count: int = 9
	for b in range(band_count):
		var t: float = float(b) / float(band_count - 1)
		var y0: float = h * t
		var c: Color = ocean.lerp(deep, t * 0.45)
		draw_rect(Rect2(0.0, y0, w, h / float(band_count) + 2.0), c)
	for i in range(14):
		var base_y: float = h * (0.04 + 0.07 * float(i))
		var amp: float = 7.0 + float(i % 4) * 3.0
		var speed: float = 0.75 + float(i % 3) * 0.25
		var phase: float = time * speed + float(i) * 1.37
		var pts: PackedVector2Array = PackedVector2Array()
		var x: float = -40.0
		while x <= w + 40.0:
			var y: float = base_y + sin(x * 0.014 + phase) * amp + sin(x * 0.031 - phase * 0.7) * amp * 0.35
			pts.append(Vector2(x, y))
			x += 28.0
		var line_col: Color = wave_col
		line_col.a = 0.18 if i % 2 == 0 else 0.12
		draw_polyline(pts, line_col, 2.5, true)
		if i % 3 == 0:
			var foam: Color = foam_col
			foam.a = 0.35
			var cx: float = fposmod(time * 36.0 + float(i) * 191.0, w + 120.0) - 60.0
			var cy: float = base_y + sin(cx * 0.014 + phase) * amp
			draw_arc(Vector2(cx, cy), 18.0, 0.2, 2.2, 12, foam, 3.0, true)
			draw_circle(Vector2(cx + 16.0, cy - 4.0), 3.0, foam)
			draw_circle(Vector2(cx + 27.0, cy + 2.0), 2.0, foam)
	for s in range(18):
		var sx: float = fposmod(float(s) * 173.3 + time * (9.0 + float(s % 4) * 4.0), w + 40.0) - 20.0
		var sy: float = fposmod(float(s) * 97.7 + sin(time + float(s)) * 18.0, h * 0.78)
		var sparkle: Color = foam_col
		sparkle.a = 0.25 + 0.2 * sin(time * 2.1 + float(s))
		draw_circle(Vector2(sx, sy), 2.4, sparkle)
