class_name IslandSurf
extends Node2D

## Статичное мелководье и прибой вокруг острова.
## Рисуется позади IslandView (show_behind_parent), строится ОДИН раз в setup().
## В _process()/_physics_process() нет перерисовки и перестроения геометрии.

const RING_STEPS := 20
const FOAM_COUNT := 10

var island: Dictionary = {}
var radius: float = 450.0
var seed_v: float = 1.0
var time: float = 0.0
var active: bool = true

var _ring_outer: PackedVector2Array = PackedVector2Array()
var _ring_mid: PackedVector2Array = PackedVector2Array()
var _ring_inner: PackedVector2Array = PackedVector2Array()
var _surf_a: PackedVector2Array = PackedVector2Array()
var _surf_b: PackedVector2Array = PackedVector2Array()
var _foam_pos: PackedVector2Array = PackedVector2Array()
var _foam_rx: PackedFloat32Array = PackedFloat32Array()
var _foam_ry: PackedFloat32Array = PackedFloat32Array()
var _foam_phase: PackedFloat32Array = PackedFloat32Array()
var _foam_col: PackedColorArray = PackedColorArray()

var _post_base: PackedVector2Array = PackedVector2Array()
var _post_side: PackedVector2Array = PackedVector2Array()
var _post_col: PackedColorArray = PackedColorArray()

var _col_outer: Color = Color("#38B6E8")
var _col_mid: Color = Color("#52C2ED")
var _col_inner: Color = Color("#6ED6F5")
var _col_foam: Color = Color("#EBF8FF")


func setup(island_data: Dictionary) -> void:
	island = island_data.duplicate(true)
	island["pos"] = Vector2.ZERO
	radius = float(island.get("radius", 450.0))
	seed_v = float(island.get("seed", 1.0))
	show_behind_parent = true
	z_index = -1
	set_process(false)
	set_physics_process(false)
	_alloc_buffers()
	_build_dock_posts()
	_rebuild()
	queue_redraw()


func _alloc_buffers() -> void:
	_ring_outer.resize(RING_STEPS)
	_ring_mid.resize(RING_STEPS)
	_ring_inner.resize(RING_STEPS)
	_surf_a.resize(RING_STEPS)
	_surf_b.resize(RING_STEPS)
	_foam_pos.resize(FOAM_COUNT)
	_foam_rx.resize(FOAM_COUNT)
	_foam_ry.resize(FOAM_COUNT)
	_foam_phase.resize(FOAM_COUNT)
	_foam_col.resize(FOAM_COUNT)
	for i in range(FOAM_COUNT):
		var a: float = TAU * float(i) / float(FOAM_COUNT) + seed_v * 0.7
		var rr: float = _coast(radius, seed_v, a)
		_foam_pos[i] = Vector2(cos(a), sin(a)) * rr * 1.045
		_foam_rx[i] = 30.0 + 10.0 * float(i % 3)
		_foam_ry[i] = 10.0 + 3.0 * float(i % 2)
		_foam_phase[i] = float(i) * 1.37 + seed_v
		var fc: Color = _col_foam
		fc.a = 0.52 + 0.18 * sin(_foam_phase[i] * 2.1)
		_foam_col[i] = fc


func _coast(r: float, s: float, angle: float) -> float:
	var wob: float = 1.0 + 0.055 * sin(angle * 3.0 + s) + 0.04 * sin(angle * 5.0 - s * 1.7) + 0.022 * sin(angle * 9.0 + s * 0.7)
	return r * wob


func _fill_ring(which: int, scale_f: float, wobble: float, wobble_phase: float) -> void:
	for i in range(RING_STEPS):
		var a: float = TAU * float(i) / float(RING_STEPS)
		var rr: float = _coast(radius, seed_v, a) * scale_f + sin(a * 6.0 + wobble_phase) * wobble
		var pt: Vector2 = Vector2(cos(a), sin(a)) * rr
		match which:
			0:
				_ring_outer[i] = pt
			1:
				_ring_mid[i] = pt
			2:
				_ring_inner[i] = pt
			3:
				_surf_a[i] = pt
			_:
				_surf_b[i] = pt


func _rebuild() -> void:
	# Статичная форма мелководья и прибоя (без анимации и перестроений в рантайме).
	_fill_ring(0, 1.56, 10.0, 0.6)
	_fill_ring(1, 1.42, 12.0, -0.75)
	_fill_ring(2, 1.28, 14.0, 0.9)
	_fill_ring(3, 1.085 + 0.018 * sin(seed_v), 6.0, 1.2)
	_fill_ring(4, 1.135 + 0.022 * sin(seed_v + 1.1), 8.0, -1.0)


func _build_dock_posts() -> void:
	_post_base.clear()
	_post_side.clear()
	_post_col.clear()
	var dir: Vector2 = WorldData.dock_direction(island)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var start: Vector2 = WorldData.dock_start(island) - dir * 28.0
	var end: Vector2 = WorldData.dock_end(island) + dir * 10.0
	var total: float = start.distance_to(end)
	var half_w: float = 27.0
	var ts: Array[float] = [4.0, total * 0.45, total - 6.0]
	var idx: int = 0
	for tv in ts:
		var base: Vector2 = start + dir * tv
		for side in [1.0, -1.0]:
			_post_base.append(base + perp * half_w * float(side))
			_post_side.append(perp * float(side))
			var ph: float = float(idx) * 1.9 + seed_v
			var pc: Color = _col_foam
			pc.a = 0.55 + 0.18 * sin(ph * 2.4)
			_post_col.append(pc)
			idx += 1


func _in_view() -> bool:
	var vp_node: Viewport = get_viewport()
	if vp_node == null:
		return true
	var cam: Camera2D = vp_node.get_camera_2d()
	if cam == null:
		return true
	var zoom_v: float = maxf(0.1, camera_safe_zoom(cam))
	var vp: Vector2 = vp_node.get_visible_rect().size / zoom_v
	var center: Vector2 = cam.get_screen_center_position()
	var world_rect: Rect2 = Rect2(center - vp * 0.5, vp)
	var cull_r: float = radius * 1.7 + 80.0
	var away: Vector2 = global_position - world_rect.get_center()
	var half: Vector2 = world_rect.size * 0.5
	var dx: float = maxf(0.0, absf(away.x) - half.x)
	var dy: float = maxf(0.0, absf(away.y) - half.y)
	return dx * dx + dy * dy <= cull_r * cull_r


func camera_safe_zoom(cam: Camera2D) -> float:
	var z: Vector2 = cam.zoom
	return (maxf(z.x, 0.01) + maxf(z.y, 0.01)) * 0.5


## Прибой статичен: переключение активности не запускает _process и не перерисовывает узел.
func set_active(value: bool) -> void:
	active = value
	set_process(false)
	set_physics_process(false)


func _draw() -> void:
	if island.is_empty():
		return
	var co: Color = _col_outer
	co.a = 0.34
	var cm: Color = _col_mid
	cm.a = 0.42
	var ci: Color = _col_inner
	ci.a = 0.50
	draw_colored_polygon(_ring_outer, co)
	draw_colored_polygon(_ring_mid, cm)
	draw_colored_polygon(_ring_inner, ci)
	var fb: Color = _col_foam
	fb.a = 0.30
	draw_colored_polygon(_surf_b, fb)
	var fa: Color = _col_foam
	fa.a = 0.48
	draw_colored_polygon(_surf_a, fa)
	# Барашки вдоль берега (статичные).
	for i in range(FOAM_COUNT):
		_draw_ellipse(_foam_pos[i], _foam_rx[i], _foam_ry[i], _foam_col[i])
	# Пена вокруг свай причала.
	for i in range(_post_base.size()):
		var center: Vector2 = _post_base[i] + _post_side[i] * 3.0
		_draw_ellipse(center, 17.0, 8.0, _post_col[i])


## Рисование овала без создания массивов в _draw().
func _draw_ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	draw_circle(center, minf(rx, ry), color)
	if rx > ry * 1.15:
		var off: float = rx - ry
		var steps: int = 3
		for i in range(1, steps):
			var t: float = float(i) / float(steps)
			var x: float = off * t
			var r2: float = ry * sqrt(maxf(0.0, 1.0 - t * t)) * 0.96
			if r2 > 0.5:
				draw_circle(center + Vector2(x, 0.0), r2, color)
				draw_circle(center - Vector2(x, 0.0), r2, color)
