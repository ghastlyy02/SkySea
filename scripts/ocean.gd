class_name OceanView
extends Control

## Единый анимированный океан Первого моря в экранных координатах.
## Палитра: #1273B8 с пятнами #0D5B99 / #1E96D6, волны и блики — только
## в видимом прямоугольнике камеры. Фаза обновляется 10 Гц, все массивы
## предвыделены, в _draw() и _rebuild_geometry() нет создания массивов.
## Лёгких штрихов волн (полосы + дуги + блики) суммарно не больше 14.

const REDRAW_INTERVAL := 1.0 / 10.0
const WAVE_COUNT := 4
const WAVE_SEGMENTS := 40
const ARC_COUNT := 6
const SPARKLE_COUNT := 4
const BLOB_COUNT := 5

var time: float = 0.0
var _phase_time: float = 0.0
var _redraw_timer: float = 0.0
var _cached_size: Vector2 = Vector2.ZERO

var _wave_pts: Array[PackedVector2Array] = []
var _wave_cols: Array[Color] = []
var _blob_pos: PackedVector2Array = PackedVector2Array()
var _blob_radius: PackedFloat32Array = PackedFloat32Array()
var _arc_pos: PackedVector2Array = PackedVector2Array()
var _arc_radius: PackedFloat32Array = PackedFloat32Array()
var _sparkle_pos: PackedVector2Array = PackedVector2Array()
var _sparkle_alpha: PackedFloat32Array = PackedFloat32Array()

var _ocean_col: Color = Color("#1273B8")
var _deep_col: Color = Color("#0D5B99")
var _teal_col: Color = Color("#1E96D6")
var _deep_soft: Color = Color(0.05, 0.36, 0.60, 0.22)
var _teal_soft: Color = Color(0.12, 0.59, 0.84, 0.24)
var _wave_col: Color = Color("#38B6E8")
var _wave_soft: Color = Color(0.22, 0.71, 0.91, 0.10)
var _deep_band: Color = Color(0.04, 0.29, 0.50, 0.16)
var _foam_col: Color = Color("#EBF8FF")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pal: Dictionary = WorldData.palette()
	_ocean_col = pal["ocean"] as Color
	_deep_col = pal["ocean_deep"] as Color
	_teal_col = pal["ocean_teal"] as Color
	_wave_col = pal["wave"] as Color
	_foam_col = pal["foam"] as Color
	_deep_soft = _deep_col
	_deep_soft.a = 0.20
	_teal_soft = _teal_col
	_teal_soft.a = 0.22
	_alloc_buffers()
	resized.connect(_on_resized)
	_rebuild_geometry()
	queue_redraw()


func _on_resized() -> void:
	if size != _cached_size:
		_cached_size = size
		_rebuild_geometry()
		queue_redraw()


func _alloc_buffers() -> void:
	_wave_pts.clear()
	_wave_cols.clear()
	for i in range(WAVE_COUNT):
		var pts: PackedVector2Array = PackedVector2Array()
		pts.resize(WAVE_SEGMENTS + 1)
		_wave_pts.append(pts)
		var c: Color = _wave_col
		c.a = 0.28 if i % 2 == 0 else 0.17
		_wave_cols.append(c)
	_blob_pos.resize(BLOB_COUNT)
	_blob_radius.resize(BLOB_COUNT)
	_arc_pos.resize(ARC_COUNT)
	_arc_radius.resize(ARC_COUNT)
	_sparkle_pos.resize(SPARKLE_COUNT)
	_sparkle_alpha.resize(SPARKLE_COUNT)


func _process(delta: float) -> void:
	time += delta
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = REDRAW_INTERVAL
		if not is_visible_in_tree():
			return
		_rebuild_geometry()
		queue_redraw()


## Геометрия обновляется на месте (10 Гц), без новых массивов и словарей.
func _rebuild_geometry() -> void:
	var w: float = maxf(size.x, 320.0)
	var h: float = maxf(size.y, 240.0)
	_cached_size = size
	_phase_time = time
	var t: float = _phase_time
	# Широкие пятна глубины и бирюзы (в пределах видимой области).
	for i in range(BLOB_COUNT):
		var phase: float = t * (0.05 + float(i) * 0.012) + float(i) * 1.73
		var bx: float = fposmod(float(i) * 0.27 * w + sin(phase) * 78.0, w + 360.0) - 180.0
		var by: float = fposmod(float(i) * 0.31 * h + cos(phase * 1.31) * 46.0, h + 220.0) - 110.0
		_blob_pos[i] = Vector2(bx, by)
		_blob_radius[i] = minf(w, h) * (0.26 + 0.055 * float(i % 3))
	# Волновые полосы (4 шт.): только в видимом прямоугольнике.
	var x_step: float = w / float(WAVE_SEGMENTS)
	for i in range(WAVE_COUNT):
		var base_y: float = h * (0.09 + 0.15 * float(i))
		var amp: float = 6.0 + float(i % 3) * 2.4
		var speed: float = 0.72 + float(i % 4) * 0.14
		var phase2: float = t * speed + float(i) * 1.41
		var pts: PackedVector2Array = _wave_pts[i]
		for s in range(WAVE_SEGMENTS + 1):
			var x: float = x_step * float(s)
			var y: float = base_y + sin(x * 0.011 + phase2) * amp + sin(x * 0.026 - phase2 * 0.7) * amp * 0.32
			pts[s] = Vector2(x, clampf(y, 2.0, h - 2.0))
	# Лёгкие дуги волн (6 шт.) строго внутри видимой области камеры.
	for i in range(ARC_COUNT):
		var rad: float = 18.0 + float(i % 3) * 7.0
		_arc_radius[i] = rad
		var lo_x: float = maxf(40.0, rad + 12.0)
		var hi_x: float = maxf(lo_x, w - lo_x)
		var lo_y: float = maxf(40.0, rad + 12.0)
		var hi_y: float = maxf(lo_y, h - lo_y)
		var ax: float = fposmod(t * (18.0 + float(i) * 5.0) + float(i) * 211.0, maxf(1.0, w + 120.0)) - 60.0
		var ay: float = h * (0.14 + float(i % 6) * 0.14) + sin(t * 0.9 + float(i) * 2.0) * 14.0
		_arc_pos[i] = Vector2(clampf(ax, lo_x, hi_x), clampf(ay, lo_y, hi_y))
	# Лёгкие блики в видимой области (4 шт.).
	for s in range(SPARKLE_COUNT):
		var sx: float = fposmod(float(s) * 173.3 + t * (7.0 + float(s % 4) * 3.5), w) 
		var sy: float = fposmod(float(s) * 97.7 + sin(t * 0.9 + float(s)) * 16.0, h * 0.86) + 8.0
		_sparkle_pos[s] = Vector2(clampf(sx, 40.0, maxf(40.0, w - 40.0)), clampf(sy, 40.0, maxf(40.0, h - 40.0)))
		_sparkle_alpha[s] = 0.26 + 0.20 * sin(t * 2.1 + float(s))


func _draw() -> void:
	var w: float = maxf(size.x, 320.0)
	var h: float = maxf(size.y, 240.0)
	var t: float = _phase_time
	draw_rect(Rect2(0.0, 0.0, w, h), _ocean_col)
	# Мягкие бирюзовые и глубокие пятна без жёстких границ.
	for i in range(BLOB_COUNT):
		var bp: Vector2 = _blob_pos[i]
		var br: float = _blob_radius[i]
		var col_outer: Color = _teal_soft if i % 2 == 0 else _deep_soft
		draw_circle(bp, br, col_outer)
		draw_circle(bp + Vector2(br * 0.18, -br * 0.08), br * 0.58, _wave_soft)
	draw_rect(Rect2(0.0, h * 0.72, w, h * 0.28), _deep_band)
	for i in range(WAVE_COUNT):
		draw_polyline(_wave_pts[i], _wave_cols[i], 2.2, true)
	for i in range(ARC_COUNT):
		var fa: Color = _foam_col
		fa.a = 0.20 + 0.09 * sin(t * 1.8 + float(i))
		draw_arc(_arc_pos[i], _arc_radius[i], 0.18, 2.35, 9, fa, 2.4, true)
		var dot_col: Color = _foam_col
		dot_col.a = fa.a * 0.9
		draw_circle(_arc_pos[i] + Vector2(_arc_radius[i] + 6.0, -3.0), 2.2, dot_col)
	for s in range(SPARKLE_COUNT):
		var sc: Color = _foam_col
		sc.a = clampf(_sparkle_alpha[s], 0.08, 0.55)
		draw_circle(_sparkle_pos[s], 2.0, sc)
