class_name AimPreview
extends Node2D

## Векторный прицел способностей в мировых координатах.
## В _draw() используются только скалярные поля и примитивы — без новых массивов.

var active: bool = false
var kind: String = "linear"
var origin: Vector2 = Vector2.ZERO
var end_pos: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.RIGHT
var aim_range: float = 300.0
var aim_radius: float = 0.0
var half_angle: float = 0.6
var color: Color = Color("#8CCBFF")
var snapped: bool = false
var canceled: bool = false
var pulse: float = 0.0


func _ready() -> void:
	z_index = 19
	visible = false
	set_process(false)


func set_aim(p_kind: String, p_origin: Vector2, p_end: Vector2, p_dir: Vector2, p_range: float, p_radius: float, p_half_angle: float, p_color: Color, p_snapped: bool, p_canceled: bool = false) -> void:
	active = true
	kind = p_kind
	origin = p_origin
	end_pos = p_end
	aim_dir = p_dir
	aim_range = p_range
	aim_radius = p_radius
	half_angle = p_half_angle
	color = p_color
	snapped = p_snapped
	canceled = p_canceled
	if not visible:
		visible = true
	queue_redraw()


func clear_aim() -> void:
	if not active and not visible:
		return
	active = false
	visible = false
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var col: Color = color
	if canceled:
		col = Color("#9AA9B8")
	elif snapped:
		col = color.lightened(0.30)
	var soft: Color = Color(col.r, col.g, col.b, 0.18)
	var mid: Color = Color(col.r, col.g, col.b, 0.58)
	var bright: Color = Color(col.r, col.g, col.b, 0.95)
	match kind:
		"cone":
			_draw_cone(soft, mid, bright)
		"aoe":
			_draw_aoe(soft, mid, bright)
		_:
			_draw_linear(soft, mid, bright)


func _draw_linear(soft: Color, mid: Color, bright: Color) -> void:
	var d: Vector2 = aim_dir
	if d.length() < 0.01:
		d = Vector2.RIGHT
	if d.length() > 1.1:
		d = d.normalized()
	var perp: Vector2 = Vector2(-d.y, d.x)
	var seg: Vector2 = end_pos - origin
	var total: float = maxf(seg.length(), 1.0)
	# Мягкая подложка, основная направляющая и короткие засечки дистанции.
	draw_line(origin, end_pos, soft, 18.0, false)
	draw_line(origin, end_pos, mid, 5.0, false)
	draw_line(origin, end_pos, bright, 1.8, false)
	for i in range(1, 5):
		var t: float = float(i) / 5.0
		var p: Vector2 = origin.lerp(end_pos, t)
		var tick: float = 7.0 if i % 2 == 0 else 4.5
		draw_line(p - perp * tick, p + perp * tick, mid, 2.2, false)
	# Наконечник-стрелка на конце направляющей.
	var tail: Vector2 = end_pos - d * 20.0
	draw_line(end_pos, tail + perp * 9.0, bright, 3.0, false)
	draw_line(end_pos, tail - perp * 9.0, bright, 3.0, false)
	draw_circle(end_pos, 5.5 if snapped else 3.8, bright)
	if snapped:
		draw_arc(end_pos, 22.0, 0.0, TAU, 16, bright, 3.0, false)
		draw_arc(end_pos, 30.0, -0.6, 0.6, 10, mid, 2.2, false)
		draw_arc(end_pos, 30.0, PI - 0.6, PI + 0.6, 10, mid, 2.2, false)
	if total < 1.0:
		return


func _draw_cone(soft: Color, mid: Color, bright: Color) -> void:
	var d: Vector2 = aim_dir
	if d.length() < 0.01:
		d = Vector2.RIGHT
	var r: float = maxf(aim_range, 10.0)
	var half: float = clampf(half_angle, 0.10, 1.45)
	var left: Vector2 = d.rotated(-half)
	var right: Vector2 = d.rotated(half)
	var left_end: Vector2 = origin + left * r
	var right_end: Vector2 = origin + right * r
	var center_end: Vector2 = origin + d * r
	# Лучи угла поражения и центральная направляющая.
	draw_line(origin, left_end, soft, 12.0, false)
	draw_line(origin, right_end, soft, 12.0, false)
	draw_line(origin, left_end, mid, 3.2, false)
	draw_line(origin, right_end, mid, 3.2, false)
	draw_line(origin, center_end, soft, 14.0, false)
	draw_line(origin, center_end, bright, 4.0, false)
	draw_line(origin, end_pos, bright, 2.0, false)
	# Дуга дальности и засечки на центральной линии.
	var base_a: float = d.angle()
	draw_arc(origin, r, base_a - half, base_a + half, 18, mid, 3.0, false)
	draw_arc(origin, r * 0.55, base_a - half * 0.72, base_a + half * 0.72, 16, Color(mid.r, mid.g, mid.b, 0.35), 2.0, false)
	for i in range(1, 4):
		var t: float = float(i) / 4.0
		var p: Vector2 = origin.lerp(end_pos, t)
		var perp: Vector2 = Vector2(-d.y, d.x)
		draw_line(p - perp * 5.0, p + perp * 5.0, mid, 2.0, false)
	draw_circle(center_end, 5.0 if snapped else 3.5, bright)
	if snapped:
		draw_circle(end_pos, 8.0, bright)
		draw_arc(end_pos, 22.0, 0.0, TAU, 16, bright, 3.0, false)


func _draw_aoe(soft: Color, mid: Color, bright: Color) -> void:
	var d: Vector2 = aim_dir
	if d.length() < 0.01:
		d = Vector2.RIGHT
	var rad: float = maxf(aim_radius, 20.0)
	draw_line(origin, end_pos, soft, 16.0, false)
	draw_line(origin, end_pos, mid, 4.0, false)
	draw_line(origin, end_pos, bright, 1.6, false)
	# Засечки на линии до выбранной точки.
	var perp: Vector2 = Vector2(-d.y, d.x)
	for i in range(1, 4):
		var t: float = float(i) / 4.0
		var p: Vector2 = origin.lerp(end_pos, t)
		draw_line(p - perp * 6.0, p + perp * 6.0, mid, 2.2, false)
	# Ровный круг радиуса поражения в выбранной точке.
	var fill: Color = Color(color.r, color.g, color.b, 0.12)
	draw_circle(end_pos, rad, fill)
	draw_arc(end_pos, rad, 0.0, TAU, 18, mid, 4.0, false)
	draw_arc(end_pos, rad * 0.62, 0.0, TAU, 18, Color(mid.r, mid.g, mid.b, 0.45), 2.0, false)
	draw_arc(end_pos, rad - 2.0, -PI * 0.5, -PI * 0.5 + TAU * 0.25, 10, bright, 2.6, false)
	# Крест-центр и маркер точки.
	draw_line(end_pos - Vector2(9.0, 0.0), end_pos + Vector2(9.0, 0.0), bright, 2.4, false)
	draw_line(end_pos - Vector2(0.0, 9.0), end_pos + Vector2(0.0, 9.0), bright, 2.4, false)
	draw_circle(end_pos, 4.5, bright)
