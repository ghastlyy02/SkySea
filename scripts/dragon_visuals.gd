class_name DragonVisuals
extends RefCounted

## Честная 2D-кинематика восточного дракона (East Dragon) и крылья/рога гибрида.
## Все буферы выделяются один раз в _init(); в _draw() нет ни одной аллокации,
## все линии/полигоны рисуются с antialiased = false.

const NODE_COUNT := 16
const SEG_LEN := 21.0
const MAX_TURN_RATE := 4.4
const WAVE_FREQ := 7.2
const WAVE_PHASE := 0.64

## Палитра по референсу East Dragon: бирюзово-изумрудное тело, тёмно-синие
## спинные шипы, расплавленная золото-оранжевая кромка брюха, золотые рога
## и фиолетовый акцент-плавник на плече.
const COL_OUTLINE := Color("#0B1026")
const COL_BODY := Color("#1FAE9C")
const COL_BODY_HI := Color("#4FE3CC")
const COL_BODY_DARK := Color("#0E6E74")
const COL_CORE := Color("#FFD75A")
const COL_BELLY := Color("#FF9E2C")
const COL_WHISKER := Color("#FFE27A")
const COL_DORSAL := Color("#111A33")
const COL_ACCENT := Color("#7D51D6")
const COL_IVORY := Color("#FFF3D0")

# --- Состояние позвоночника ---
var nodes: PackedVector2Array = PackedVector2Array()
var half_width: PackedFloat32Array = PackedFloat32Array()
var node_up: PackedVector2Array = PackedVector2Array()
var head_angle: float = 0.0
var facing: int = 1
var initialized: bool = false
var time: float = 0.0
var _last_head: Vector2 = Vector2.ZERO

# --- Предвыделенные буферы полигонов/полилиний ---
var _back_pts: PackedVector2Array = PackedVector2Array()
var _belly_pts: PackedVector2Array = PackedVector2Array()
var _belly_line: PackedVector2Array = PackedVector2Array()
var _out_pts: PackedVector2Array = PackedVector2Array()
var _body_pts: PackedVector2Array = PackedVector2Array()
var _core_pts: PackedVector2Array = PackedVector2Array()
var _belly_band: PackedVector2Array = PackedVector2Array()
var _fin_pts: PackedVector2Array = PackedVector2Array()
var _crest_pts: PackedVector2Array = PackedVector2Array()
var _crest_base: PackedVector2Array = PackedVector2Array()
var _head_pts: PackedVector2Array = PackedVector2Array()
var _head_out: PackedVector2Array = PackedVector2Array()
var _head_core: PackedVector2Array = PackedVector2Array()
var _horn_a: PackedVector2Array = PackedVector2Array()
var _horn_b: PackedVector2Array = PackedVector2Array()
var _whisker_a: PackedVector2Array = PackedVector2Array()
var _whisker_b: PackedVector2Array = PackedVector2Array()
var _leg_buf: PackedVector2Array = PackedVector2Array()
var _tuft_pts: PackedVector2Array = PackedVector2Array()
var _tuft_out: PackedVector2Array = PackedVector2Array()
var _tuft_core: PackedVector2Array = PackedVector2Array()
var _wing_buf: PackedVector2Array = PackedVector2Array()
var _wing_core: PackedVector2Array = PackedVector2Array()
# --- Посегментные квады тела: miter-вершины и буферы без аллокаций ---
var _seg_up: PackedVector2Array = PackedVector2Array()
var _miter: PackedVector2Array = PackedVector2Array()
var _la: PackedVector2Array = PackedVector2Array()
var _lb: PackedVector2Array = PackedVector2Array()
var _quad_buf: PackedVector2Array = PackedVector2Array()
var _tri_buf: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	nodes.resize(NODE_COUNT)
	half_width.resize(NODE_COUNT)
	node_up.resize(NODE_COUNT)
	# Профиль полуширины: широкая шея/грудь, ровное тело, плавное сужение к хвосту.
	var hw: PackedFloat32Array = PackedFloat32Array([
		15.6, 15.2, 14.6, 14.0, 13.6, 13.2, 12.8, 12.4,
		11.8, 11.0, 10.0, 8.8, 7.4, 5.8, 4.0, 2.2
	])
	var i: int = 0
	while i < NODE_COUNT:
		half_width[i] = hw[i]
		i += 1
	_back_pts.resize(NODE_COUNT)
	_belly_pts.resize(NODE_COUNT)
	_belly_line.resize(NODE_COUNT)
	node_up.resize(NODE_COUNT)
	_out_pts.resize(NODE_COUNT * 2)
	_body_pts.resize(NODE_COUNT * 2)
	_core_pts.resize(NODE_COUNT * 2)
	_belly_band.resize(NODE_COUNT * 2)
	_fin_pts.resize(4)
	_crest_pts.resize(25)
	_crest_base.resize(13)
	_head_pts.resize(10)
	_head_out.resize(10)
	_head_core.resize(5)
	_horn_a.resize(4)
	_horn_b.resize(4)
	_whisker_a.resize(9)
	_whisker_b.resize(9)
	_leg_buf.resize(4)
	_tuft_pts.resize(9)
	_tuft_out.resize(9)
	_tuft_core.resize(6)
	_wing_buf.resize(8)
	_wing_core.resize(6)
	_seg_up.resize(NODE_COUNT)
	_miter.resize(NODE_COUNT)
	_la.resize(NODE_COUNT)
	_lb.resize(NODE_COUNT)
	_quad_buf.resize(4)
	_tri_buf.resize(3)


func reset_spine(head_world: Vector2, dir: Vector2, keep_facing: int = 0) -> void:
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	head_angle = atan2(d.y, d.x)
	if absf(d.x) > 0.18:
		facing = 1 if d.x > 0.0 else -1
	elif keep_facing != 0:
		facing = keep_facing
	else:
		facing = 1
	_last_head = head_world
	var i: int = 0
	while i < NODE_COUNT:
		nodes[i] = head_world - d * (SEG_LEN * float(i))
		i += 1
	initialized = true


func update(delta: float, head_world: Vector2, desired_dir: Vector2, moving: bool) -> void:
	time += delta
	if not initialized:
		reset_spine(head_world, desired_dir if desired_dir.length() > 0.05 else Vector2.RIGHT)
		return
	if _last_head.distance_squared_to(head_world) > 700.0 * 700.0:
		reset_spine(head_world, desired_dir if desired_dir.length() > 0.05 else Vector2(cos(head_angle), sin(head_angle)), facing)
		return
	_last_head = head_world
	# Сглаженный угол головы с жёстким лимитом угловой скорости.
	if moving and desired_dir.length() > 0.05:
		var want: float = atan2(desired_dir.y, desired_dir.x)
		var diff: float = wrapf(want - head_angle, -PI, PI)
		var max_step: float = MAX_TURN_RATE * delta
		head_angle = wrapf(head_angle + clampf(diff, -max_step, max_step), -PI, PI)
	var fwd: Vector2 = Vector2(cos(head_angle), sin(head_angle))
	# Гистерезис знака ориентации: переключаем только при уверенном пересечении вертикали.
	if fwd.x > 0.16:
		facing = 1
	elif fwd.x < -0.16:
		facing = -1
	# Follow-the-leader: голова в head_world, каждый узел строго на segLen от предыдущего.
	nodes[0] = head_world
	var speed_k: float = 1.0 if moving else 0.45
	var i: int = 1
	while i < NODE_COUNT:
		var prev: Vector2 = nodes[i - 1]
		var old: Vector2 = nodes[i]
		var u: Vector2 = old - prev
		if u.length_squared() < 0.0004:
			u = -fwd
		else:
			u = u.normalized()
		if i == 1:
			# Шея плавно следует за сглаженным углом головы.
			u = u.lerp(-fwd, 0.54)
			if u.length_squared() < 0.0004:
				u = -fwd
			u = u.normalized()
		var perp: Vector2 = Vector2(-u.y, u.x)
		# Затухающая поперечная волна: максимум в середине тела, минимум у головы/хвоста.
		var taper: float = sin(PI * float(i) / float(NODE_COUNT - 1)) * 0.80 + 0.20
		var wave: float = sin(time * WAVE_FREQ - float(i) * WAVE_PHASE) * 0.15 * taper * speed_k
		var dir_seg: Vector2 = (u + perp * wave).normalized()
		nodes[i] = prev + dir_seg * SEG_LEN
		i += 1


## Отрисовка полного восточного дракона в локальных координатах Player (offset = -global_position).
## Тело собирается из отдельных выпуклых квадов на каждый сегмент: соседние сегменты
## делят общие miter-вершины, поэтому при изгибе, петле или перевороте facing
## длинные самопересекающиеся полигоны не ломают триангуляцию и части тела не пропадают.
func draw_east(canvas: CanvasItem, offset: Vector2, t: float) -> void:
	if not initialized:
		return
	# 1) Направления сегментов (к голове) и «спина» up = (uy*facing, -ux*facing).
	var s: int = 0
	while s < NODE_COUNT - 1:
		var da: Vector2 = nodes[s] - nodes[s + 1]
		if da.length_squared() > 0.0004:
			da = da.normalized()
			_seg_up[s] = Vector2(da.y * float(facing), -da.x * float(facing))
		else:
			_seg_up[s] = Vector2(0.0, -1.0)
		s += 1
	# 2) Сглаженные miter-векторы в узлах (общие для соседних сегментов).
	var i: int = 0
	while i < NODE_COUNT:
		var ref: Vector2 = _seg_up[0]
		var m: Vector2 = ref
		if i == NODE_COUNT - 1:
			ref = _seg_up[NODE_COUNT - 2]
			m = ref
		elif i > 0:
			ref = _seg_up[i - 1]
			m = _seg_up[i - 1] + _seg_up[i]
			if m.length_squared() < 0.0004:
				m = ref
		if m.length_squared() < 0.0004:
			m = Vector2(0.0, -1.0)
		m = m.normalized()
		node_up[i] = m
		var dp: float = maxf(0.58, m.dot(ref))
		_miter[i] = m * minf(1.65, 1.0 / dp)
		var p: Vector2 = nodes[i] + offset
		var hw: float = half_width[i]
		_back_pts[i] = p + _miter[i] * hw
		_belly_pts[i] = p - _miter[i] * hw
		_belly_line[i] = p - _miter[i] * (hw * 0.62)
		i += 1
	# 3) Дальняя пара лап (под телом).
	_draw_leg(canvas, offset, 2, 0.55, COL_OUTLINE, COL_BODY_DARK, false)
	_draw_leg(canvas, offset, 5, 0.50, COL_OUTLINE, COL_BODY_DARK, false)
	# 4) Слои тела: тёмный контур -> бирюзовое тело -> светлый блик спины -> пламя брюха.
	_draw_band(canvas, offset, 1.0, -1.0, 2.8, COL_OUTLINE)
	_draw_band(canvas, offset, 1.0, -1.0, 0.0, COL_BODY)
	_draw_band(canvas, offset, 0.90, 0.54, 0.0, COL_BODY_HI)
	_draw_band(canvas, offset, -0.46, -1.0, 0.0, COL_BELLY)
	# 5) Раскалённая линия и рёбра брюха.
	canvas.draw_polyline(_belly_line, COL_CORE, 2.8, false)
	var rib: int = 2
	while rib < NODE_COUNT - 1:
		var pr: Vector2 = nodes[rib] + offset
		var upr: Vector2 = _miter[rib]
		var hwr: float = half_width[rib]
		canvas.draw_line(pr - upr * (hwr * 0.34), pr - upr * (hwr * 0.95), COL_BODY_DARK, 1.8, false)
		rib += 2
	# 6) Фиолетовый плавник-акцент на плече.
	i = 2
	var pf: Vector2 = nodes[i] + offset
	var pfu: Vector2 = node_up[i]
	var pfd: Vector2 = nodes[i] - nodes[i + 1]
	if pfd.length_squared() > 0.0004:
		pfd = pfd.normalized()
	else:
		pfd = Vector2.RIGHT
	_fin_pts[0] = pf + pfu * (half_width[i] * 0.70)
	_fin_pts[1] = pf + pfu * (half_width[i] + 19.0) - pfd * 8.0
	_fin_pts[2] = pf + pfu * (half_width[i] + 11.0) - pfd * 25.0
	_fin_pts[3] = pf + pfu * (half_width[i] * 0.70) - pfd * 15.0
	canvas.draw_colored_polygon(_fin_pts, COL_ACCENT)
	# 7) Пилообразный тёмно-синий спинной гребень отдельными треугольниками.
	_build_crest(canvas)
	# 8) Ближняя пара лап (поверх тела).
	_draw_leg(canvas, offset, 3, 0.95, COL_OUTLINE, COL_BODY_HI, true)
	_draw_leg(canvas, offset, 6, 0.90, COL_OUTLINE, COL_BODY_HI, true)
	# 9) Огненная кисточка на кончике хвоста.
	_draw_tail_tuft(canvas, offset, t)
	# 10) Рогатая голова (зеркалится по facing), усы, глаз.
	_draw_head(canvas, offset, t)


## Заливка полосы тела по сегментам: top_k/bot_k — доли полуширины вдоль miter
## (положительные — спина, отрицательные — брюхо), pad — запас контура.
func _draw_band(canvas: CanvasItem, offset: Vector2, top_k: float, bot_k: float, pad: float, col: Color) -> void:
	var i: int = 0
	while i < NODE_COUNT:
		var p: Vector2 = nodes[i] + offset
		var m: Vector2 = _miter[i]
		var hw: float = half_width[i]
		_la[i] = p + m * (top_k * hw + pad)
		_lb[i] = p + m * (bot_k * hw - pad)
		i += 1
	i = 0
	while i < NODE_COUNT - 1:
		_quad_buf[0] = _la[i]
		_quad_buf[1] = _la[i + 1]
		_quad_buf[2] = _lb[i + 1]
		_quad_buf[3] = _lb[i]
		canvas.draw_colored_polygon(_quad_buf, col)
		i += 1


func _build_crest(canvas: CanvasItem) -> void:
	# Верхняя кромка гребня: 13 опорных точек спины от шеи к хвосту.
	var k: int = 0
	var idx: int = 1
	while idx <= 13:
		_crest_base[k] = _back_pts[idx]
		k += 1
		idx += 1
	# Каждый зуб — отдельный треугольник (никаких самопересекающихся «змей»).
	var segi: int = 11
	while segi >= 0:
		var a: int = segi
		var b: int = segi + 1
		var pa: Vector2 = _crest_base[a]
		var pb: Vector2 = _crest_base[b]
		var midp: Vector2 = (pa + pb) * 0.5
		var upm: Vector2 = node_up[a + 1] + node_up[b + 1]
		if upm.length_squared() > 0.0004:
			upm = upm.normalized()
		else:
			upm = Vector2(0.0, -1.0)
		var h: float = 11.0 + 5.0 * sin(time * 5.0 + float(segi) * 0.9)
		_tri_buf[0] = pa
		_tri_buf[1] = pb
		_tri_buf[2] = midp + upm * h
		canvas.draw_colored_polygon(_tri_buf, COL_DORSAL)
		segi -= 1
	canvas.draw_polyline(_crest_base, COL_CORE, 2.4, false)


func _draw_leg(canvas: CanvasItem, offset: Vector2, idx: int, phase: float, col_dark: Color, col_main: Color, near: bool) -> void:
	var p: Vector2 = nodes[idx] + offset
	var up_i: Vector2 = node_up[idx]
	var hw: float = half_width[idx]
	var dir_f: Vector2 = (nodes[idx - 1] - nodes[idx]).normalized() if (nodes[idx - 1] - nodes[idx]).length_squared() > 0.0004 else Vector2.RIGHT
	var belly: Vector2 = -up_i
	var anchor: Vector2 = p + belly * (hw * 0.55)
	var swing: float = sin(time * 6.0 + phase * 5.0 + float(idx)) * 2.4
	var knee: Vector2 = anchor + belly * (10.0 if near else 8.0) + dir_f * (swing + 5.0)
	var foot: Vector2 = knee + belly * 3.0 - dir_f * 7.0 + Vector2(0.0, 4.5)
	_leg_buf[0] = anchor
	_leg_buf[1] = knee
	_leg_buf[2] = foot
	_leg_buf[3] = foot + dir_f * 6.0 + belly * 2.0
	canvas.draw_polyline(_leg_buf, col_dark, 6.4 if near else 5.4, false)
	canvas.draw_polyline(_leg_buf, col_main, 3.4 if near else 2.6, false)
	# Три коротких когтя.
	var claw_dir: Vector2 = (foot - knee)
	if claw_dir.length_squared() < 0.0004:
		claw_dir = belly
	claw_dir = claw_dir.normalized()
	for c in range(3):
		var ang: float = (float(c) - 1.0) * 0.48
		var cd: Vector2 = claw_dir.rotated(ang)
		canvas.draw_line(foot, foot + cd * 7.5, COL_OUTLINE, 3.4, false)
		canvas.draw_line(foot, foot + cd * 6.6, COL_CORE if near else COL_BELLY, 1.8, false)


func _draw_tail_tuft(canvas: CanvasItem, offset: Vector2, t: float) -> void:
	var tail: Vector2 = nodes[NODE_COUNT - 1] + offset
	var before: Vector2 = nodes[NODE_COUNT - 2] + offset
	var td: Vector2 = tail - before
	if td.length_squared() < 0.0004:
		td = Vector2(1.0, 0.0)
	td = td.normalized()
	var perp: Vector2 = Vector2(-td.y, td.x)
	var up_t: Vector2 = node_up[NODE_COUNT - 1]
	var base: Vector2 = tail - td * 2.0
	# 9 точек пламени: основание у хвоста -> рваные языки вперёд.
	_tuft_pts[0] = base + perp * 4.6
	_tuft_pts[1] = base + td * 13.0 + perp * 8.5
	_tuft_pts[2] = base + td * 22.0 + perp * 3.2 + up_t * sin(t * 9.0) * 2.0
	_tuft_pts[3] = base + td * 27.0 - perp * 2.2
	_tuft_pts[4] = base + td * 34.0 + up_t * (3.0 + sin(t * 11.0) * 3.0)
	_tuft_pts[5] = base + td * 28.0 - perp * 7.0
	_tuft_pts[6] = base + td * 20.0 - perp * 9.0
	_tuft_pts[7] = base + td * 11.0 - perp * 6.5
	_tuft_pts[8] = base - td * 2.0 - perp * 1.5
	var i: int = 0
	while i < 9:
		_tuft_out[i] = base + (_tuft_pts[i] - base) * 1.18
		i += 1
	_tuft_core[0] = base + td * 2.0 + perp * 0.5
	_tuft_core[1] = base + td * 11.0 + perp * 2.6
	_tuft_core[2] = base + td * 21.0 + up_t * sin(t * 10.0) * 1.6
	_tuft_core[3] = base + td * 17.0 - perp * 1.2
	_tuft_core[4] = base + td * 9.0 - perp * 1.8
	_tuft_core[5] = base + td * 2.0 - perp * 0.5
	canvas.draw_colored_polygon(_tuft_out, COL_OUTLINE)
	canvas.draw_colored_polygon(_tuft_pts, COL_BELLY)
	canvas.draw_colored_polygon(_tuft_core, COL_CORE)


func _draw_head(canvas: CanvasItem, offset: Vector2, t: float) -> void:
	var h: Vector2 = nodes[0] + offset
	var d0: Vector2 = nodes[0] - nodes[1]
	var f: Vector2 = Vector2(cos(head_angle), sin(head_angle))
	if d0.length_squared() > 0.0004:
		f = f.lerp(d0.normalized(), 0.45)
		if f.length_squared() < 0.0004:
			f = Vector2(1.0, 0.0)
		f = f.normalized()
	var up_h: Vector2 = Vector2(f.y * float(facing), -f.x * float(facing))
	# Точки головы в локальных осях (forward = f, up = up_h).
	_head_pts[0] = h - f * 11.0 + up_h * 4.0
	_head_pts[1] = h + f * 1.0 + up_h * 12.5
	_head_pts[2] = h + f * 13.0 + up_h * 12.0
	_head_pts[3] = h + f * 25.5 + up_h * 5.0
	_head_pts[4] = h + f * 27.0 - up_h * 2.0
	_head_pts[5] = h + f * 20.0 - up_h * 5.0
	_head_pts[6] = h + f * 21.0 - up_h * 10.0
	_head_pts[7] = h + f * 6.0 - up_h * 11.0
	_head_pts[8] = h - f * 7.0 - up_h * 6.0
	_head_pts[9] = h - f * 12.0 - up_h * 1.0
	var i: int = 0
	while i < 10:
		_head_out[i] = h + (_head_pts[i] - h) * 1.16
		i += 1
	# Рога: дальний и ближний (зеркалятся по facing через up_h).
	_horn_a[0] = h + f * 3.0 + up_h * 10.5
	_horn_a[1] = h - f * 7.0 + up_h * 20.0
	_horn_a[2] = h - f * 18.0 + up_h * 25.0
	_horn_a[3] = h - f * 25.0 + up_h * 22.0
	_horn_b[0] = h - f * 5.0 + up_h * 7.5
	_horn_b[1] = h - f * 14.0 + up_h * 15.0
	_horn_b[2] = h - f * 24.0 + up_h * 17.5
	_horn_b[3] = h - f * 30.0 + up_h * 14.0
	canvas.draw_polyline(_horn_b, COL_OUTLINE, 6.0, false)
	canvas.draw_polyline(_horn_b, COL_BODY_DARK, 3.4, false)
	canvas.draw_polyline(_horn_a, COL_OUTLINE, 6.8, false)
	canvas.draw_polyline(_horn_a, COL_BELLY, 3.8, false)
	canvas.draw_polyline(_horn_a, COL_CORE, 1.8, false)
	# Голова: контур, бирюзовое тело, светлая морда/блик.
	canvas.draw_colored_polygon(_head_out, COL_OUTLINE)
	canvas.draw_colored_polygon(_head_pts, COL_BODY)
	_head_core[0] = h + f * 12.0 + up_h * 8.5
	_head_core[1] = h + f * 24.0 + up_h * 4.0
	_head_core[2] = h + f * 25.0 - up_h * 0.5
	_head_core[3] = h + f * 17.0 - up_h * 1.5
	_head_core[4] = h + f * 7.0 + up_h * 2.5
	canvas.draw_colored_polygon(_head_core, COL_BODY_HI)
	# Золотая бровь-плавник, пасть и два клыка.
	canvas.draw_line(h + f * 4.0 + up_h * 9.5, h + f * 15.0 + up_h * 8.0, COL_CORE, 2.6, false)
	canvas.draw_line(h + f * 25.0 - up_h * 1.8, h + f * 15.5 - up_h * 5.2, COL_OUTLINE, 2.0, false)
	canvas.draw_line(h + f * 23.5 - up_h * 2.2, h + f * 21.0 - up_h * 6.6, COL_IVORY, 2.2, false)
	canvas.draw_line(h + f * 19.0 - up_h * 3.6, h + f * 17.0 - up_h * 7.2, COL_IVORY, 2.0, false)
	# Глаз и ноздря.
	var eye: Vector2 = h + f * 11.0 + up_h * 6.8
	canvas.draw_circle(eye, 3.4, COL_OUTLINE)
	canvas.draw_circle(eye, 2.3, COL_CORE)
	canvas.draw_circle(eye + f * 0.7, 1.05, COL_OUTLINE)
	canvas.draw_circle(h + f * 23.0 + up_h * 1.8, 1.4, COL_OUTLINE)
	# Усы: две длинные плавные 2D-полилинии, колышущиеся во времени.
	var base_a: Vector2 = h + f * 21.0 + up_h * 2.5
	var base_b: Vector2 = h + f * 20.0 - up_h * 3.5
	var k: int = 0
	while k < 9:
		var tt: float = float(k) / 8.0
		var sweep: float = tt * 48.0
		var wave_a: float = sin(t * 5.5 - tt * 5.0) * (2.0 + tt * 5.5) + tt * 9.0
		var wave_b: float = sin(t * 5.0 - tt * 4.6 + 1.1) * (2.0 + tt * 4.8) + tt * 4.0
		_whisker_a[k] = base_a - f * sweep + up_h * (wave_a - tt * 8.0)
		_whisker_b[k] = base_b - f * (sweep * 0.82) - up_h * (wave_b + tt * 12.0)
		k += 1
	canvas.draw_polyline(_whisker_b, COL_OUTLINE, 3.2, false)
	canvas.draw_polyline(_whisker_b, COL_BODY_HI, 1.8, false)
	canvas.draw_polyline(_whisker_a, COL_OUTLINE, 3.6, false)
	canvas.draw_polyline(_whisker_a, COL_WHISKER, 2.1, false)


## Крылья гибрида за спиной (рисуются до чубрика). base — нижняя точка тела.
func draw_hybrid_wings(canvas: CanvasItem, base: Vector2, fdir: Vector2, t: float, alpha: float = 1.0, spread: float = 1.0) -> void:
	var f: Vector2 = fdir
	if f.length() < 0.05:
		f = Vector2.RIGHT
	f = f.normalized()
	var side: Vector2 = Vector2(-f.y, f.x)
	if side.y > 0.0:
		side = -side
	var center: Vector2 = base + Vector2(0.0, -54.0)
	var flap: float = 0.5 + 0.5 * sin(t * 5.2)
	var span: float = (62.0 + flap * 7.0) * spread
	var col_dark: Color = COL_OUTLINE
	var col_mid: Color = Color(COL_BODY_DARK.r, COL_BODY_DARK.g, COL_BODY_DARK.b, 0.97 * alpha)
	var col_edge: Color = Color(COL_BELLY.r, COL_BELLY.g, COL_BELLY.b, alpha)
	# Левое крыло.
	_wing_buf[0] = center
	_wing_buf[1] = center + Vector2(-span * 0.60, -26.0 - flap * 6.0)
	_wing_buf[2] = center + Vector2(-span, -46.0 - flap * 10.0)
	_wing_buf[3] = center + Vector2(-span * 0.80, -16.0)
	_wing_buf[4] = center + Vector2(-span * 0.98, 6.0)
	_wing_buf[5] = center + Vector2(-span * 0.64, 2.0)
	_wing_buf[6] = center + Vector2(-span * 0.54, 26.0)
	_wing_buf[7] = center + Vector2(-13.0, 10.0)
	_draw_wing_poly(canvas, col_dark, col_mid, col_edge, alpha, center, side, -1.0, span, flap)
	# Правое крыло (зеркально относительно вертикальной оси тела).
	_wing_buf[0] = center
	_wing_buf[1] = center + Vector2(span * 0.60, -26.0 - flap * 6.0)
	_wing_buf[2] = center + Vector2(span, -46.0 - flap * 10.0)
	_wing_buf[3] = center + Vector2(span * 0.80, -16.0)
	_wing_buf[4] = center + Vector2(span * 0.98, 6.0)
	_wing_buf[5] = center + Vector2(span * 0.64, 2.0)
	_wing_buf[6] = center + Vector2(span * 0.54, 26.0)
	_wing_buf[7] = center + Vector2(13.0, 10.0)
	_draw_wing_poly(canvas, col_dark, col_mid, col_edge, alpha, center, side, 1.0, span, flap)


func _draw_wing_poly(canvas: CanvasItem, col_dark: Color, col_mid: Color, col_edge: Color, alpha: float, center: Vector2, side: Vector2, sgn: float, span: float, flap: float) -> void:
	# Контур (слегка расширенный) + тёмная мембрана + огненные прожилки и кромка.
	var i: int = 0
	while i < 8:
		_wing_buf[i] = center + (_wing_buf[i] - center) * 1.10
		i += 1
	canvas.draw_colored_polygon(_wing_buf, col_dark)
	i = 0
	while i < 8:
		_wing_buf[i] = center + (_wing_buf[i] - center) * 0.90
		i += 1
	canvas.draw_colored_polygon(_wing_buf, col_mid)
	_wing_core[0] = center
	_wing_core[1] = center + Vector2(sgn * span * 0.34, -22.0 - flap * 3.0)
	_wing_core[2] = center + Vector2(sgn * span * 0.64, -32.0 - flap * 5.0)
	_wing_core[3] = center + Vector2(sgn * span * 0.48, -8.0)
	_wing_core[4] = center + Vector2(sgn * span * 0.56, 8.0)
	_wing_core[5] = center + Vector2(sgn * 12.0, 3.0)
	canvas.draw_colored_polygon(_wing_core, Color(COL_BODY.g, COL_BODY.b, COL_BODY.r * 0.6, 0.78 * alpha))
	# Огненная кромка верхней дуги крыла.
	_wing_core[0] = _wing_buf[1]
	_wing_core[1] = _wing_buf[2]
	_wing_core[2] = _wing_buf[3]
	_wing_core[3] = _wing_buf[4]
	_wing_core[4] = _wing_buf[5]
	_wing_core[5] = _wing_buf[6]
	canvas.draw_polyline(_wing_core, Color(col_edge.r, col_edge.g, col_edge.b, 0.88 * alpha), 2.4, false)
	# Костные спицы.
	canvas.draw_line(center, _wing_buf[2], col_edge, 2.6, false)
	canvas.draw_line(center, center + Vector2(sgn * span * 0.94, 2.0), Color(COL_CORE.r, COL_CORE.g, COL_CORE.b, 0.82 * alpha), 1.8, false)
	canvas.draw_line(center, center + Vector2(sgn * span * 0.52, 22.0), col_edge, 1.8, false)
	canvas.draw_line(center, center + Vector2(sgn * span * 0.30, -20.0), Color(COL_CORE.r, COL_CORE.g, COL_CORE.b, 0.7 * alpha), 1.5, false)


## Рога и огненный венец гибрида поверх головы чубрика.
func draw_hybrid_horns(canvas: CanvasItem, base: Vector2, fdir: Vector2, t: float, sc: float = 1.22, alpha: float = 1.0) -> void:
	var top: Vector2 = base + Vector2(0.0, -84.0 * sc)
	var f: Vector2 = fdir
	if f.length() < 0.05:
		f = Vector2.RIGHT
	f = f.normalized()
	var side: Vector2 = Vector2(-f.y, f.x)
	if side.y < 0.0:
		side = -side
	# Два изогнутых рога по бокам макушки.
	var l0: Vector2 = top + Vector2(-11.0, 6.0)
	var l1: Vector2 = top + Vector2(-20.0, -8.0)
	var l2: Vector2 = top + Vector2(-18.0, -23.0)
	var r0: Vector2 = top + Vector2(11.0, 6.0)
	var r1: Vector2 = top + Vector2(20.0, -8.0)
	var r2: Vector2 = top + Vector2(18.0, -23.0)
	_leg_buf[0] = l0
	_leg_buf[1] = l1
	_leg_buf[2] = l2
	_leg_buf[3] = l2 + Vector2(-3.0, -5.0)
	canvas.draw_polyline(_leg_buf, COL_OUTLINE, 6.0, false)
	canvas.draw_polyline(_leg_buf, Color(COL_BODY_HI.r, COL_BODY_HI.g, COL_BODY_HI.b, alpha), 3.2, false)
	canvas.draw_polyline(_leg_buf, Color(COL_CORE.r, COL_CORE.g, COL_CORE.b, alpha), 1.5, false)
	_leg_buf[0] = r0
	_leg_buf[1] = r1
	_leg_buf[2] = r2
	_leg_buf[3] = r2 + Vector2(3.0, -5.0)
	canvas.draw_polyline(_leg_buf, COL_OUTLINE, 6.0, false)
	canvas.draw_polyline(_leg_buf, Color(COL_BODY_HI.r, COL_BODY_HI.g, COL_BODY_HI.b, alpha), 3.2, false)
	canvas.draw_polyline(_leg_buf, Color(COL_CORE.r, COL_CORE.g, COL_CORE.b, alpha), 1.5, false)
	# Огненная искра между рогами (буфер _head_core ровно из 5 точек).
	var flick: float = 3.0 + sin(t * 8.0) * 2.0
	_head_core[0] = top + Vector2(0.0, -16.0 - flick)
	_head_core[1] = top + Vector2(5.0, -6.0)
	_head_core[2] = top + Vector2(0.0, 1.0)
	_head_core[3] = top + Vector2(-5.0, -6.0)
	_head_core[4] = top + Vector2(-2.0, -10.0)
	canvas.draw_colored_polygon(_head_core, Color(COL_CORE.r, COL_CORE.g, COL_CORE.b, 0.90 * alpha))
	# Небольшой отблеск-чешуйки на плече.
	canvas.draw_line(base + Vector2(-13.0 * sc, -38.0 * sc), base + Vector2(13.0 * sc, -38.0 * sc), Color(COL_CORE.r, COL_CORE.g, COL_CORE.b, 0.35 * alpha), 2.2, false)
