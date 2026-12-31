class_name OceanView
extends Control

## Лёгкий слой бликов поверх сплошного фона океана (#1273B8, ColorRect OceanBg).
## В _draw() — не больше 10 коротких линий-бликов в видимой области камеры.
## Обновление 8 Гц (0.125 с), все буферы предвыделены, в _draw() нет новых массивов.

const REDRAW_INTERVAL := 0.125
const SPARKLE_COUNT := 10

var time: float = 0.0
var _redraw_timer: float = 0.0

var _sp_a: PackedVector2Array = PackedVector2Array()
var _sp_b: PackedVector2Array = PackedVector2Array()
var _sp_col: PackedColorArray = PackedColorArray()
var _sp_alt: PackedFloat32Array = PackedFloat32Array()
var _sp_len: PackedFloat32Array = PackedFloat32Array()

var _foam_col: Color = Color("#EBF8FF")
var _wave_col: Color = Color("#7FD4F5")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pal: Dictionary = WorldData.palette()
	if pal.has("foam"):
		_foam_col = pal["foam"] as Color
	if pal.has("wave"):
		_wave_col = pal["wave"] as Color
	_alloc_buffers()
	_rebuild_geometry()
	set_process(true)
	queue_redraw()


func _alloc_buffers() -> void:
	_sp_a.resize(SPARKLE_COUNT)
	_sp_b.resize(SPARKLE_COUNT)
	_sp_col.resize(SPARKLE_COUNT)
	_sp_alt.resize(SPARKLE_COUNT)
	_sp_len.resize(SPARKLE_COUNT)


func _process(delta: float) -> void:
	time += delta
	_redraw_timer -= delta
	if _redraw_timer > 0.0:
		return
	_redraw_timer = REDRAW_INTERVAL
	if not is_visible_in_tree():
		return
	_rebuild_geometry()
	queue_redraw()


## Геометрия бликов обновляется на месте (8 Гц), без новых массивов и строк.
func _rebuild_geometry() -> void:
	var w: float = maxf(size.x, 320.0)
	var h: float = maxf(size.y, 240.0)
	var t: float = time
	for i in range(SPARKLE_COUNT):
		var fi: float = float(i)
		var sx: float = fposmod(fi * 197.3 + t * (14.0 + float(i % 4) * 5.0), w)
		var sy: float = fposmod(fi * 131.7 + sin(t * 0.8 + fi * 1.7) * 22.0, h)
		var cx: float = clampf(sx, 24.0, maxf(24.0, w - 24.0))
		var cy: float = clampf(sy, 24.0, maxf(24.0, h - 24.0))
		var ln: float = 7.0 + float(i % 3) * 3.0
		_sp_len[i] = ln
		_sp_a[i] = Vector2(cx - ln, cy)
		_sp_b[i] = Vector2(cx + ln, cy - 1.2)
		var a: float = 0.16 + 0.14 * sin(t * 1.9 + fi * 1.3)
		if a < 0.05:
			a = 0.05
		_sp_alt[i] = a
		var base: Color = _foam_col if i % 3 != 0 else _wave_col
		_sp_col[i] = Color(base.r, base.g, base.b, a)


func _draw() -> void:
	for i in range(SPARKLE_COUNT):
		draw_line(_sp_a[i], _sp_b[i], _sp_col[i], 1.8, false)
