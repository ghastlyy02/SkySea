class_name OceanView
extends Control

## Анимированный океан в экранных координатах: лёгкие полоски волн и блики.
## Обновляется не чаще 15 Гц; точки волн хранятся в предвыделенных массивах
## и обновляются на месте, без пересоздания PackedVector2Array в _draw().

const REDRAW_INTERVAL := 1.0 / 15.0
const WAVE_COUNT := 8
const WAVE_SEGMENTS := 56
const SPARKLE_COUNT := 10
const WAVE_BASE_Y: Array[float] = [0.05, 0.13, 0.21, 0.29, 0.37, 0.45, 0.53, 0.61]
const WAVE_AMP: Array[float] = [7.0, 11.0, 8.5, 13.0, 9.0, 12.0, 8.0, 10.5]
const WAVE_SPEED: Array[float] = [0.75, 1.0, 0.8, 1.25, 0.9, 1.1, 0.7, 1.0]

var dark_mode: bool = false
var time: float = 0.0
var _redraw_timer: float = 0.0
var _cached_size: Vector2 = Vector2.ZERO
var _wave_pts: Array[PackedVector2Array] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_alloc_waves()
	resized.connect(_on_resized)
	queue_redraw()


func _on_resized() -> void:
	if size != _cached_size:
		_cached_size = size
		_alloc_waves()
		queue_redraw()


func _alloc_waves() -> void:
	_wave_pts.clear()
	for i in range(WAVE_COUNT):
		var pts: PackedVector2Array = PackedVector2Array()
		pts.resize(WAVE_SEGMENTS + 1)
		_wave_pts.append(pts)


func _process(delta: float) -> void:
	time += delta
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = REDRAW_INTERVAL
		queue_redraw()


func _draw() -> void:
	var pal: Dictionary = WorldData.palette(dark_mode)
	var ocean: Color = pal["ocean"]
	var deep: Color = pal["ocean_deep"]
	var wave_col: Color = pal["wave"]
	var foam_col: Color = pal["foam"]
	var w: float = maxf(size.x, 320.0)
	var h: float = maxf(size.y, 240.0)
	if size != _cached_size:
		_cached_size = size
		_alloc_waves()
	# Фон и мягкие полосы глубины.
	draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), ocean)
	var band_count: int = 6
	for b in range(band_count):
		var t: float = float(b) / float(band_count - 1)
		var y0: float = h * t
		var c: Color = ocean.lerp(deep, t * 0.45)
		draw_rect(Rect2(0.0, y0, w, h / float(band_count) + 2.0), c)
	# Полоски волн: ограниченное количество, обновление точек на месте.
	if _wave_pts.size() != WAVE_COUNT:
		_alloc_waves()
	var span: float = w + 40.0
	var x_step: float = span / float(WAVE_SEGMENTS)
	for i in range(WAVE_COUNT):
		var base_y: float = h * WAVE_BASE_Y[i]
		var amp: float = WAVE_AMP[i]
		var speed: float = WAVE_SPEED[i]
		var phase: float = time * speed + float(i) * 1.37
		var pts: PackedVector2Array = _wave_pts[i]
		var x: float = -20.0
		for s in range(WAVE_SEGMENTS + 1):
			var y: float = base_y + sin(x * 0.014 + phase) * amp + sin(x * 0.031 - phase * 0.7) * amp * 0.35
			pts[s] = Vector2(x, y)
			x += x_step
		_wave_pts[i] = pts
		var line_col: Color = wave_col
		line_col.a = 0.18 if i % 2 == 0 else 0.12
		draw_polyline(pts, line_col, 2.5, true)
		if i % 4 == 0:
			var foam: Color = foam_col
			foam.a = 0.32
			var cx: float = fposmod(time * 36.0 + float(i) * 191.0, w + 120.0) - 60.0
			var cy: float = base_y + sin(cx * 0.014 + phase) * amp
			draw_arc(Vector2(cx, cy), 18.0, 0.2, 2.2, 10, foam, 3.0, true)
			draw_circle(Vector2(cx + 16.0, cy - 4.0), 3.0, foam)
	# Лёгкие блики на воде.
	for s in range(SPARKLE_COUNT):
		var sx: float = fposmod(float(s) * 173.3 + time * (9.0 + float(s % 4) * 4.0), w + 40.0) - 20.0
		var sy: float = fposmod(float(s) * 97.7 + sin(time + float(s)) * 18.0, h * 0.78)
		var sparkle: Color = foam_col
		sparkle.a = 0.22 + 0.16 * sin(time * 2.1 + float(s))
		draw_circle(Vector2(sx, sy), 2.4, sparkle)
