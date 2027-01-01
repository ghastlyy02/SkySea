class_name FruitVisuals
extends RefCounted

## Единый процедурный рендерер 8 физических плодов для гача-барабана,
## инвентаря/сундука, дропа, рук героини и HUD.
## Мягкий squircle (28% стороны), наклон при покачивании, овальная тень,
## верхний глянец, закрученный черенок с листиком, без жёстких обводок.
## Геометрия предрасчитана, буферы переиспользуются — без аллокаций в _draw().

const TBL := 48
const SQUIRCLE_SEG := 24

static var _pal: Dictionary = {
	"whirlwind": {"base": Color("#8CCBFF"), "dark": Color("#4C9FE0"), "light": Color("#EAF6FF"), "tier": 0},
	"slash": {"base": Color("#CBD5E1"), "dark": Color("#8797AA"), "light": Color("#FFFFFF"), "tier": 0},
	"flame": {"base": Color("#FF8A3D"), "dark": Color("#D4571E"), "light": Color("#FFD98A"), "tier": 0},
	"ice": {"base": Color("#8FE3FF"), "dark": Color("#44B4E4"), "light": Color("#F4FCFF"), "tier": 0},
	"light": {"base": Color("#FFE680"), "dark": Color("#D9A32B"), "light": Color("#FFFBE2"), "tier": 1},
	"magma": {"base": Color("#FF5B2E"), "dark": Color("#A52B12"), "light": Color("#FFD36E"), "tier": 1},
	"thunder": {"base": Color("#B48CFF"), "dark": Color("#6C47C9"), "light": Color("#F4ECFF"), "tier": 2},
	"portal": {"base": Color("#8C7BFF"), "dark": Color("#4936B8"), "light": Color("#E6E0FF"), "tier": 2},
	"dragon_east": {"base": Color("#FF5A24"), "dark": Color("#7A1B10"), "light": Color("#FFE066"), "tier": 2}
}

static var _cos_t: PackedFloat32Array = PackedFloat32Array()
static var _sin_t: PackedFloat32Array = PackedFloat32Array()
static var _sq_cos: PackedFloat32Array = PackedFloat32Array()
static var _sq_sin: PackedFloat32Array = PackedFloat32Array()
static var _buf12: PackedVector2Array = PackedVector2Array()
static var _buf24: PackedVector2Array = PackedVector2Array()
static var _buf8: PackedVector2Array = PackedVector2Array()
static var _buf6: PackedVector2Array = PackedVector2Array()
static var _buf7: PackedVector2Array = PackedVector2Array()
static var _flame_out: Array[Vector2] = [
	Vector2(0.0, -0.62), Vector2(0.30, -0.20), Vector2(0.42, 0.16),
	Vector2(0.28, 0.50), Vector2(0.0, 0.58), Vector2(-0.28, 0.50),
	Vector2(-0.42, 0.16), Vector2(-0.30, -0.20)
]
static var _flame_in: Array[Vector2] = [
	Vector2(0.0, -0.22), Vector2(0.18, 0.04), Vector2(0.22, 0.28),
	Vector2(0.0, 0.46), Vector2(-0.22, 0.28), Vector2(-0.18, 0.04)
]
static var _bolt_shape: Array[Vector2] = [
	Vector2(-0.12, -0.62), Vector2(0.36, -0.62), Vector2(0.08, -0.08),
	Vector2(0.38, -0.08), Vector2(-0.24, 0.64), Vector2(-0.04, 0.12),
	Vector2(-0.36, 0.12)
]


static func _ensure_geo() -> void:
	if _cos_t.size() == TBL:
		return
	_cos_t.resize(TBL)
	_sin_t.resize(TBL)
	var i: int = 0
	while i < TBL:
		var a: float = TAU * float(i) / float(TBL)
		_cos_t[i] = cos(a)
		_sin_t[i] = sin(a)
		i += 1
	_sq_cos.resize(SQUIRCLE_SEG)
	_sq_sin.resize(SQUIRCLE_SEG)
	i = 0
	while i < SQUIRCLE_SEG:
		var a2: float = TAU * float(i) / float(SQUIRCLE_SEG)
		var c: float = cos(a2)
		var s: float = sin(a2)
		var sx: float = 1.0 if c >= 0.0 else -1.0
		var sy: float = 1.0 if s >= 0.0 else -1.0
		_sq_cos[i] = sx * sqrt(absf(c))
		_sq_sin[i] = sy * sqrt(absf(s))
		i += 1
	_buf12.resize(12)
	_buf24.resize(SQUIRCLE_SEG)
	_buf8.resize(8)
	_buf6.resize(6)
	_buf7.resize(7)


static func _rot_cs(p: Vector2, c: float, s: float) -> Vector2:
	return Vector2(p.x * c - p.y * s, p.x * s + p.y * c)


## Овал из 12 предрасчитанных точек без создания массивов.
static func _draw_ellipse12(canvas: CanvasItem, center: Vector2, rx: float, ry: float, ang: float, color: Color) -> void:
	var ca: float = cos(ang)
	var sa: float = sin(ang)
	var i: int = 0
	while i < 12:
		var ti: int = i * 4
		var x: float = _cos_t[ti] * rx
		var y: float = _sin_t[ti] * ry
		_buf12[i] = Vector2(center.x + x * ca - y * sa, center.y + x * sa + y * ca)
		i += 1
	canvas.draw_colored_polygon(_buf12, color)


## Мягкий squircle (24 точки) одним полигоном.
static func _draw_squircle(canvas: CanvasItem, center: Vector2, half: float, ang: float, color: Color) -> void:
	var ca: float = cos(ang)
	var sa: float = sin(ang)
	var i: int = 0
	while i < SQUIRCLE_SEG:
		var x: float = _sq_cos[i] * half
		var y: float = _sq_sin[i] * half
		_buf24[i] = Vector2(center.x + x * ca - y * sa, center.y + x * sa + y * ca)
		i += 1
	canvas.draw_colored_polygon(_buf24, color)


static func draw_fruit_icon(canvas: CanvasItem, fruit_id: String, center: Vector2, size: float, time: float) -> void:
	if canvas == null or size <= 1.0:
		return
	if _cos_t.size() != TBL:
		_ensure_geo()
	var info: Dictionary = _pal.get(fruit_id, _pal["whirlwind"]) as Dictionary
	var base_c: Color = info["base"] as Color
	var dark_c: Color = info["dark"] as Color
	var light_c: Color = info["light"] as Color
	var tier: int = int(info.get("tier", 0))
	var half: float = size * 0.34
	var phase: float = float(absi(fruit_id.hash()) % 628) * 0.01
	var bob: float = sin(time * 2.2 + phase) * size * 0.025
	var c: Vector2 = center + Vector2(0.0, bob)

	# Пульсирующая аура редких и легендарных.
	if tier >= 1:
		var aura_col: Color = light_c if tier == 1 else base_c
		var pulse: float = 0.5 + 0.5 * sin(time * 2.6 + phase)
		var ring_r: float = size * (0.50 + 0.045 * pulse)
		var rc: Color = aura_col
		rc.a = 0.30 + 0.24 * pulse
		canvas.draw_arc(c, ring_r, 0.0, TAU, 12, rc, maxf(1.5, size * 0.035), false)
		rc.a = 0.16 + 0.12 * (1.0 - pulse)
		canvas.draw_arc(c, ring_r + size * 0.075, 0.0, TAU, 12, rc, maxf(1.0, size * 0.02), false)
		var particles: int = 4 if tier >= 2 else 3
		for i in range(particles):
			var pa: float = time * (1.6 if tier >= 2 else 1.25) + float(i) * TAU / float(particles) + phase
			var orbit: float = size * (0.52 + 0.03 * sin(time * 2.0 + float(i)))
			var pp: Vector2 = c + Vector2(cos(pa) * orbit, sin(pa) * orbit * 0.82)
			var pc: Color = light_c
			pc.a = 0.85
			canvas.draw_circle(pp, maxf(1.6, size * 0.045), pc)
			pc.a = 0.30
			canvas.draw_circle(pp, maxf(2.6, size * 0.082), pc)

	# Мягкая овальная тень под плодом.
	var sh: Color = Color(0.06, 0.18, 0.29, 0.20)
	_draw_ellipse12(canvas, center + Vector2(0.0, size * 0.42), size * 0.34, size * 0.11, 0.0, sh)

	var tilt: float = sin(time * 1.75 + phase) * 0.11
	var tc: float = cos(tilt)
	var ts: float = sin(tilt)

	# Черенок с завитком и листиком (позади тела плода).
	var stem_col: Color = Color("#4A7C3A")
	var sw: float = maxf(1.8, size * 0.07)
	var stem_a: Vector2 = c + _rot_cs(Vector2(0.0, -half * 0.92), tc, ts)
	var stem_b: Vector2 = c + _rot_cs(Vector2(half * 0.18, -half * 1.34), tc, ts)
	var stem_c: Vector2 = c + _rot_cs(Vector2(half * 0.48, -half * 1.30), tc, ts)
	var stem_d: Vector2 = c + _rot_cs(Vector2(half * 0.54, -half * 1.05), tc, ts)
	canvas.draw_line(stem_a, stem_b, stem_col, sw, false)
	canvas.draw_line(stem_b, stem_c, stem_col, sw, false)
	canvas.draw_line(stem_c, stem_d, stem_col, sw * 0.85, false)
	canvas.draw_circle(stem_b, sw * 0.5, stem_col)
	canvas.draw_circle(stem_c, sw * 0.5, stem_col)
	var leaf_c: Vector2 = c + _rot_cs(Vector2(half * 0.52, -half * 1.36), tc, ts)
	var leaf_col: Color = Color("#5DB96F")
	_draw_ellipse12(canvas, leaf_c, half * 0.36, half * 0.17, tilt - 0.45, leaf_col)
	canvas.draw_line(leaf_c - _rot_cs(Vector2(half * 0.24, 0.0), tc, ts), leaf_c + _rot_cs(Vector2(half * 0.30, 0.0), tc, ts), leaf_col.lightened(0.3), maxf(1.0, size * 0.025), false)

	# Тело: мягкий squircle с лёгким затемнением нижней части.
	_draw_squircle(canvas, c, half, tilt, base_c)
	var shade_c: Color = dark_c
	shade_c.a = 0.34
	var shade_off: Vector2 = _rot_cs(Vector2(half * 0.06, half * 0.14), tc, ts)
	_draw_squircle(canvas, c + shade_off, half * 0.78, tilt, shade_c)

	# Верхний глянец.
	var gloss_c: Color = Color(1.0, 1.0, 1.0, 0.34)
	var gloss_off: Vector2 = _rot_cs(Vector2(-half * 0.24, -half * 0.44), tc, ts)
	_draw_ellipse12(canvas, c + gloss_off, half * 0.50, half * 0.20, tilt - 0.12, gloss_c)
	canvas.draw_circle(c + _rot_cs(Vector2(half * 0.38, -half * 0.46), tc, ts), maxf(1.4, half * 0.10), Color(1.0, 1.0, 1.0, 0.45))

	# Мотив стихии внутри squircle.
	_draw_motif(canvas, fruit_id, c, half, tilt, tc, ts, time, phase, base_c, dark_c, light_c)


static func _draw_motif(canvas: CanvasItem, fruit_id: String, c: Vector2, half: float, tilt: float, tc: float, ts: float, time: float, phase: float, base_c: Color, dark_c: Color, light_c: Color) -> void:
	var lw: float = maxf(1.6, half * 0.16)
	match fruit_id:
		"whirlwind":
			for i in range(3):
				var r: float = half * (0.58 - float(i) * 0.15)
				var a0: float = tilt + float(i) * 1.7 + time * (1.2 + float(i) * 0.3)
				canvas.draw_arc(c, r, a0, a0 + PI * 1.25, 10, light_c, lw * (0.85 - float(i) * 0.12), false)
			canvas.draw_circle(c + Vector2(-half * 0.08, half * 0.08), half * 0.11, Color(1.0, 1.0, 1.0, 0.88))
		"slash":
			canvas.draw_line(c + _rot_cs(Vector2(-half * 0.52, half * 0.46), tc, ts), c + _rot_cs(Vector2(half * 0.52, -half * 0.46), tc, ts), light_c, lw * 1.25, false)
			canvas.draw_line(c + _rot_cs(Vector2(-half * 0.10, -half * 0.08), tc, ts), c + _rot_cs(Vector2(half * 0.50, -half * 0.48), tc, ts), dark_c, lw * 0.55, false)
			canvas.draw_line(c + _rot_cs(Vector2(-half * 0.36, -half * 0.30), tc, ts), c + _rot_cs(Vector2(half * 0.30, half * 0.34), tc, ts), light_c, lw * 0.85, false)
		"flame":
			var fi: int = 0
			while fi < 8:
				_buf8[fi] = c + _rot_cs(_flame_out[fi] * half, tc, ts)
				fi += 1
			canvas.draw_colored_polygon(_buf8, light_c)
			fi = 0
			while fi < 6:
				_buf6[fi] = c + _rot_cs(_flame_in[fi] * half, tc, ts)
				fi += 1
			canvas.draw_colored_polygon(_buf6, Color(1.0, 1.0, 1.0, 0.82))
		"ice":
			for i in range(6):
				var a: float = tilt + float(i) * PI / 3.0 + 0.25
				var ca: float = cos(a)
				var sa: float = sin(a)
				var dir: Vector2 = Vector2(ca, sa)
				canvas.draw_line(c + dir * half * 0.14, c + dir * half * 0.62, light_c, lw * 0.72, false)
				var br: Vector2 = c + dir * half * 0.42
				var bd: Vector2 = Vector2(cos(a + 0.75), sin(a + 0.75))
				var bd2: Vector2 = Vector2(cos(a - 0.75), sin(a - 0.75))
				canvas.draw_line(br, br + bd * half * 0.18, light_c, lw * 0.45, false)
				canvas.draw_line(br, br + bd2 * half * 0.18, light_c, lw * 0.45, false)
			canvas.draw_circle(c, half * 0.15, Color(1.0, 1.0, 1.0, 0.9))
		"light":
			var pulse: float = 0.5 + 0.5 * sin(time * 3.0 + phase)
			canvas.draw_circle(c, half * (0.30 + 0.04 * pulse), light_c)
			canvas.draw_circle(c, half * 0.16, Color(1.0, 1.0, 1.0, 0.92))
			for i in range(8):
				var ra: float = tilt + float(i) * TAU / 8.0 + time * 0.35
				var rdir: Vector2 = Vector2(cos(ra), sin(ra))
				canvas.draw_line(c + rdir * half * 0.42, c + rdir * half * (0.64 + 0.05 * pulse), Color(1.0, 0.97, 0.82, 0.88), lw * 0.52, false)
		"magma":
			canvas.draw_circle(c + Vector2(0.0, half * 0.08), half * 0.30, dark_c)
			canvas.draw_circle(c + Vector2(-half * 0.06, half * 0.02), half * 0.24, base_c.lightened(0.12))
			canvas.draw_circle(c + Vector2(-half * 0.08, -half * 0.04), half * 0.14, light_c)
			var crack1: Vector2 = c + _rot_cs(Vector2(-half * 0.58, -half * 0.18), tc, ts)
			var crack2: Vector2 = c + _rot_cs(Vector2(-half * 0.16, half * 0.06), tc, ts)
			var crack3: Vector2 = c + _rot_cs(Vector2(half * 0.10, -half * 0.10), tc, ts)
			var crack4: Vector2 = c + _rot_cs(Vector2(half * 0.56, half * 0.22), tc, ts)
			canvas.draw_line(crack1, crack2, dark_c, lw * 0.62, false)
			canvas.draw_line(crack2, crack3, dark_c, lw * 0.62, false)
			canvas.draw_line(crack3, crack4, dark_c, lw * 0.62, false)
			canvas.draw_line(crack2, c + _rot_cs(Vector2(-half * 0.24, half * 0.50), tc, ts), dark_c, lw * 0.45, false)
			canvas.draw_line(crack3, c + _rot_cs(Vector2(half * 0.34, -half * 0.46), tc, ts), light_c, lw * 0.36, false)
		"thunder":
			var bi: int = 0
			while bi < 7:
				_buf7[bi] = c + _rot_cs(_bolt_shape[bi] * half, tc, ts)
				bi += 1
			canvas.draw_colored_polygon(_buf7, light_c)
			canvas.draw_line(c + _rot_cs(Vector2(0.18, -half * 0.52), tc, ts), c + _rot_cs(Vector2(0.02, -half * 0.10), tc, ts), Color(1.0, 1.0, 1.0, 0.95), lw * 0.36, false)
			for i in range(2):
				var sa: float = time * 2.2 + float(i) * 2.4 + phase
				canvas.draw_circle(c + Vector2(cos(sa) * half * 0.52, sin(sa) * half * 0.48), half * 0.055, Color(1.0, 0.96, 0.76, 0.85))
		"portal":
			var spin: float = time * 1.6 + phase
			canvas.draw_circle(c, half * 0.50, dark_c)
			canvas.draw_arc(c, half * 0.50, tilt + spin, tilt + spin + PI * 1.35, 12, light_c, lw * 0.72, false)
			canvas.draw_arc(c, half * 0.32, tilt - spin + PI, tilt - spin + TAU, 10, base_c.lightened(0.35), lw * 0.55, false)
			canvas.draw_circle(c, half * 0.17, Color(1.0, 1.0, 1.0, 0.9))
			for i in range(3):
				var pa: float = -spin + float(i) * TAU / 3.0
				canvas.draw_circle(c + Vector2(cos(pa), sin(pa)) * half * 0.40, half * 0.055, Color(1.0, 1.0, 1.0, 0.85))
		"dragon_east":
			# Свёрнутый восточный дракон: S-образное тело, рогатая голова и огненный гребень.
			var dr: Vector2 = c + _rot_cs(Vector2(-half * 0.04, half * 0.10), tc, ts)
			canvas.draw_arc(dr, half * 0.44, -0.35 + sin(time * 1.8 + phase) * 0.12, PI * 1.22, 12, dark_c, lw * 1.15, false)
			canvas.draw_arc(dr, half * 0.44, -0.20 + sin(time * 1.8 + phase) * 0.12, PI * 1.02, 12, base_c.lightened(0.16), lw * 0.62, false)
			canvas.draw_arc(dr + Vector2(0.0, half * 0.02), half * 0.28, 0.2, PI * 0.95, 10, light_c, lw * 0.42, false)
			var hd: Vector2 = c + _rot_cs(Vector2(half * 0.30, -half * 0.30), tc, ts)
			canvas.draw_circle(hd, half * 0.19, dark_c)
			canvas.draw_circle(hd + Vector2(-half * 0.02, half * 0.015), half * 0.14, base_c.lightened(0.12))
			canvas.draw_circle(hd + Vector2(-half * 0.07, -half * 0.04), half * 0.055, light_c)
			canvas.draw_circle(hd + Vector2(-half * 0.08, -half * 0.04), half * 0.025, dark_c)
			var h1: Vector2 = c + _rot_cs(Vector2(half * 0.28, -half * 0.48), tc, ts)
			var h2: Vector2 = c + _rot_cs(Vector2(half * 0.50, -half * 0.36), tc, ts)
			var h3: Vector2 = c + _rot_cs(Vector2(half * 0.58, -half * 0.52), tc, ts)
			canvas.draw_line(h1, h2, light_c, lw * 0.80, false)
			canvas.draw_line(h2, h3, light_c, lw * 0.52, false)
			var h4: Vector2 = c + _rot_cs(Vector2(half * 0.08, -half * 0.42), tc, ts)
			canvas.draw_line(hd, h4, light_c, lw * 0.62, false)
			var fa: float = time * 2.4 + phase
			for i in range(3):
				var ap: float = fa - float(i) * 0.55
				var fp: Vector2 = c + _rot_cs(Vector2(half * 0.56, -half * 0.18), tc, ts) + Vector2(cos(ap), sin(ap)) * half * (0.14 + float(i) * 0.08)
				canvas.draw_circle(fp, half * (0.07 - float(i) * 0.012), Color(1.0, 0.78, 0.38, 0.9 - float(i) * 0.18))
		_:
			canvas.draw_circle(c, half * 0.32, light_c)
