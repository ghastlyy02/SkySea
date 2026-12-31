class_name FruitVisuals
extends RefCounted

## Единый процедурный рендерер 8 физических плодов для гача-барабана,
## инвентаря/сундука, дропа, рук героини и HUD.
## Мягкий squircle (28% стороны), наклон при покачивании, овальная тень,
## верхний глянец, закрученный черенок с листиком, без жёстких обводок.
## Редкие/легендарные получают пульсирующее кольцо ауры и орбитальные частицы.

const SQUIRCLE_STEPS := 28
const ELLIPSE_STEPS := 16

static var _pal: Dictionary = {
	"whirlwind": {"base": Color("#8CCBFF"), "dark": Color("#4C9FE0"), "light": Color("#EAF6FF"), "tier": 0},
	"slash": {"base": Color("#CBD5E1"), "dark": Color("#8797AA"), "light": Color("#FFFFFF"), "tier": 0},
	"flame": {"base": Color("#FF8A3D"), "dark": Color("#D4571E"), "light": Color("#FFD98A"), "tier": 0},
	"ice": {"base": Color("#8FE3FF"), "dark": Color("#44B4E4"), "light": Color("#F4FCFF"), "tier": 0},
	"light": {"base": Color("#FFE680"), "dark": Color("#D9A32B"), "light": Color("#FFFBE2"), "tier": 1},
	"magma": {"base": Color("#FF5B2E"), "dark": Color("#A52B12"), "light": Color("#FFD36E"), "tier": 1},
	"thunder": {"base": Color("#B48CFF"), "dark": Color("#6C47C9"), "light": Color("#F4ECFF"), "tier": 2},
	"portal": {"base": Color("#8C7BFF"), "dark": Color("#4936B8"), "light": Color("#E6E0FF"), "tier": 2}
}


static func _rot(p: Vector2, ang: float) -> Vector2:
	var c: float = cos(ang)
	var s: float = sin(ang)
	return Vector2(p.x * c - p.y * s, p.x * s + p.y * c)


static func _ring_poly(center: Vector2, rx: float, ry: float, ang: float, steps: int = ELLIPSE_STEPS) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(steps)
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		var p: Vector2 = Vector2(cos(a) * rx, sin(a) * ry)
		pts[i] = center + _rot(p, ang)
	return pts


static func _squircle_poly(center: Vector2, half: float, ang: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(SQUIRCLE_STEPS)
	for i in range(SQUIRCLE_STEPS):
		var a: float = TAU * float(i) / float(SQUIRCLE_STEPS)
		var c: float = cos(a)
		var s: float = sin(a)
		var sx: float = 1.0 if c >= 0.0 else -1.0
		var sy: float = 1.0 if s >= 0.0 else -1.0
		var p: Vector2 = Vector2(sx * sqrt(absf(c)) * half, sy * sqrt(absf(s)) * half)
		pts[i] = center + _rot(p, ang)
	return pts


static func draw_fruit_icon(canvas: CanvasItem, fruit_id: String, center: Vector2, size: float, time: float) -> void:
	if canvas == null or size <= 1.0:
		return
	var info: Dictionary = _pal.get(fruit_id, _pal["whirlwind"]) as Dictionary
	var base: Color = info["base"] as Color
	var dark_c: Color = info["dark"] as Color
	var light_c: Color = info["light"] as Color
	var tier: int = int(info.get("tier", 0))
	var half: float = size * 0.34
	var phase: float = float(absi(fruit_id.hash()) % 628) * 0.01
	var bob: float = sin(time * 2.2 + phase) * size * 0.025
	var c: Vector2 = center + Vector2(0.0, bob)

	# Пульсирующая аура редких и легендарных.
	if tier >= 1:
		var aura_col: Color = light_c if tier == 1 else base
		var pulse: float = 0.5 + 0.5 * sin(time * 2.6 + phase)
		var ring_r: float = size * (0.50 + 0.045 * pulse)
		var rc: Color = aura_col
		rc.a = 0.30 + 0.24 * pulse
		canvas.draw_arc(c, ring_r, 0.0, TAU, 18, rc, maxf(1.5, size * 0.035), true)
		rc.a = 0.16 + 0.12 * (1.0 - pulse)
		canvas.draw_arc(c, ring_r + size * 0.075, 0.0, TAU, 18, rc, maxf(1.0, size * 0.02), true)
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
	canvas.draw_colored_polygon(_ring_poly(center + Vector2(0.0, size * 0.42), size * 0.34, size * 0.11, 0.0, 14), sh)

	var tilt: float = sin(time * 1.75 + phase) * 0.11

	# Черенок с завитком и листиком (позади тела плода).
	var stem_col: Color = Color("#4A7C3A")
	var sw: float = maxf(1.8, size * 0.07)
	var stem_a: Vector2 = c + _rot(Vector2(0.0, -half * 0.92), tilt)
	var stem_b: Vector2 = c + _rot(Vector2(half * 0.18, -half * 1.34), tilt)
	var stem_c: Vector2 = c + _rot(Vector2(half * 0.48, -half * 1.30), tilt)
	var stem_d: Vector2 = c + _rot(Vector2(half * 0.54, -half * 1.05), tilt)
	canvas.draw_line(stem_a, stem_b, stem_col, sw, true)
	canvas.draw_line(stem_b, stem_c, stem_col, sw, true)
	canvas.draw_line(stem_c, stem_d, stem_col, sw * 0.85, true)
	canvas.draw_circle(stem_b, sw * 0.5, stem_col)
	canvas.draw_circle(stem_c, sw * 0.5, stem_col)
	var leaf_c: Vector2 = c + _rot(Vector2(half * 0.52, -half * 1.36), tilt)
	var leaf_col: Color = Color("#5DB96F")
	canvas.draw_colored_polygon(_ring_poly(leaf_c, half * 0.36, half * 0.17, tilt - 0.45, 12), leaf_col)
	canvas.draw_line(leaf_c - _rot(Vector2(half * 0.24, 0.0), tilt - 0.45), leaf_c + _rot(Vector2(half * 0.30, 0.0), tilt - 0.45), leaf_col.lightened(0.3), maxf(1.0, size * 0.025), true)

	# Тело: мягкий squircle с лёгким затемнением нижней части.
	var body_poly: PackedVector2Array = _squircle_poly(c, half, tilt)
	canvas.draw_colored_polygon(body_poly, base)
	var shade_c: Color = dark_c
	shade_c.a = 0.34
	var shade_poly: PackedVector2Array = _squircle_poly(c + _rot(Vector2(half * 0.06, half * 0.14), tilt), half * 0.78, tilt)
	canvas.draw_colored_polygon(shade_poly, shade_c)

	# Верхний глянец.
	var gloss_c: Color = Color(1.0, 1.0, 1.0, 0.34)
	var gloss_poly: PackedVector2Array = _ring_poly(c + _rot(Vector2(-half * 0.24, -half * 0.44), tilt), half * 0.50, half * 0.20, tilt - 0.12, 14)
	canvas.draw_colored_polygon(gloss_poly, gloss_c)
	canvas.draw_circle(c + _rot(Vector2(half * 0.38, -half * 0.46), tilt), maxf(1.4, half * 0.10), Color(1.0, 1.0, 1.0, 0.45))

	# Мотив стихии внутри squircle.
	_draw_motif(canvas, fruit_id, c, half, tilt, time, phase, base, dark_c, light_c)


static func _draw_motif(canvas: CanvasItem, fruit_id: String, c: Vector2, half: float, tilt: float, time: float, phase: float, base: Color, dark_c: Color, light_c: Color) -> void:
	var lw: float = maxf(1.6, half * 0.16)
	match fruit_id:
		"whirlwind":
			for i in range(3):
				var r: float = half * (0.58 - float(i) * 0.15)
				var a0: float = tilt + float(i) * 1.7 + time * (1.2 + float(i) * 0.3)
				canvas.draw_arc(c, r, a0, a0 + PI * 1.25, 14, light_c, lw * (0.85 - float(i) * 0.12), true)
			canvas.draw_circle(c + Vector2(-half * 0.08, half * 0.08), half * 0.11, Color(1.0, 1.0, 1.0, 0.88))
		"slash":
			canvas.draw_line(c + _rot(Vector2(-half * 0.52, half * 0.46), tilt), c + _rot(Vector2(half * 0.52, -half * 0.46), tilt), light_c, lw * 1.25, true)
			canvas.draw_line(c + _rot(Vector2(-half * 0.10, -half * 0.08), tilt), c + _rot(Vector2(half * 0.50, -half * 0.48), tilt), dark_c, lw * 0.55, true)
			canvas.draw_line(c + _rot(Vector2(-half * 0.36, -half * 0.30), tilt), c + _rot(Vector2(half * 0.30, half * 0.34), tilt), light_c, lw * 0.85, true)
		"flame":
			var outer: PackedVector2Array = PackedVector2Array()
			var local_out: Array[Vector2] = [
				Vector2(0.0, -0.62), Vector2(0.30, -0.20), Vector2(0.42, 0.16),
				Vector2(0.28, 0.50), Vector2(0.0, 0.58), Vector2(-0.28, 0.50),
				Vector2(-0.42, 0.16), Vector2(-0.30, -0.20)
			]
			for pv in local_out:
				outer.append(c + _rot((pv as Vector2) * half, tilt))
			canvas.draw_colored_polygon(outer, light_c)
			var inner: PackedVector2Array = PackedVector2Array()
			var local_in: Array[Vector2] = [
				Vector2(0.0, -0.22), Vector2(0.18, 0.04), Vector2(0.22, 0.28),
				Vector2(0.0, 0.46), Vector2(-0.22, 0.28), Vector2(-0.18, 0.04)
			]
			for pv2 in local_in:
				inner.append(c + _rot((pv2 as Vector2) * half, tilt))
			canvas.draw_colored_polygon(inner, Color(1.0, 1.0, 1.0, 0.82))
		"ice":
			for i in range(6):
				var a: float = tilt + float(i) * PI / 3.0 + 0.25
				var dir: Vector2 = Vector2(cos(a), sin(a))
				canvas.draw_line(c + dir * half * 0.14, c + dir * half * 0.62, light_c, lw * 0.72, true)
				var br: Vector2 = c + dir * half * 0.42
				var bd: Vector2 = Vector2(cos(a + 0.75), sin(a + 0.75))
				var bd2: Vector2 = Vector2(cos(a - 0.75), sin(a - 0.75))
				canvas.draw_line(br, br + bd * half * 0.18, light_c, lw * 0.45, true)
				canvas.draw_line(br, br + bd2 * half * 0.18, light_c, lw * 0.45, true)
			canvas.draw_circle(c, half * 0.15, Color(1.0, 1.0, 1.0, 0.9))
		"light":
			var pulse: float = 0.5 + 0.5 * sin(time * 3.0 + phase)
			canvas.draw_circle(c, half * (0.30 + 0.04 * pulse), light_c)
			canvas.draw_circle(c, half * 0.16, Color(1.0, 1.0, 1.0, 0.92))
			for i in range(8):
				var ra: float = tilt + float(i) * TAU / 8.0 + time * 0.35
				var rdir: Vector2 = Vector2(cos(ra), sin(ra))
				canvas.draw_line(c + rdir * half * 0.42, c + rdir * half * (0.64 + 0.05 * pulse), Color(1.0, 0.97, 0.82, 0.88), lw * 0.52, true)
		"magma":
			canvas.draw_circle(c + Vector2(0.0, half * 0.08), half * 0.30, dark_c)
			canvas.draw_circle(c + Vector2(-half * 0.06, half * 0.02), half * 0.24, base.lightened(0.12))
			canvas.draw_circle(c + Vector2(-half * 0.08, -half * 0.04), half * 0.14, light_c)
			var crack1: Vector2 = c + _rot(Vector2(-half * 0.58, -half * 0.18), tilt)
			var crack2: Vector2 = c + _rot(Vector2(-half * 0.16, half * 0.06), tilt)
			var crack3: Vector2 = c + _rot(Vector2(half * 0.10, -half * 0.10), tilt)
			var crack4: Vector2 = c + _rot(Vector2(half * 0.56, half * 0.22), tilt)
			canvas.draw_line(crack1, crack2, dark_c, lw * 0.62, true)
			canvas.draw_line(crack2, crack3, dark_c, lw * 0.62, true)
			canvas.draw_line(crack3, crack4, dark_c, lw * 0.62, true)
			canvas.draw_line(crack2, c + _rot(Vector2(-half * 0.24, half * 0.50), tilt), dark_c, lw * 0.45, true)
			canvas.draw_line(crack3, c + _rot(Vector2(half * 0.34, -half * 0.46), tilt), light_c, lw * 0.36, true)
		"thunder":
			var bolt: PackedVector2Array = PackedVector2Array()
			var local_b: Array[Vector2] = [
				Vector2(-0.12, -0.62), Vector2(0.36, -0.62), Vector2(0.08, -0.08),
				Vector2(0.38, -0.08), Vector2(-0.24, 0.64), Vector2(-0.04, 0.12),
				Vector2(-0.36, 0.12)
			]
			for bv in local_b:
				bolt.append(c + _rot((bv as Vector2) * half, tilt))
			canvas.draw_colored_polygon(bolt, light_c)
			canvas.draw_line(c + _rot(Vector2(0.18, -half * 0.52), tilt), c + _rot(Vector2(0.02, -half * 0.10), tilt), Color(1.0, 1.0, 1.0, 0.95), lw * 0.36, true)
			for i in range(2):
				var sa: float = time * 2.2 + float(i) * 2.4 + phase
				canvas.draw_circle(c + Vector2(cos(sa) * half * 0.52, sin(sa) * half * 0.48), half * 0.055, Color(1.0, 0.96, 0.76, 0.85))
		"portal":
			var spin: float = time * 1.6 + phase
			canvas.draw_circle(c, half * 0.50, dark_c)
			canvas.draw_arc(c, half * 0.50, tilt + spin, tilt + spin + PI * 1.35, 18, light_c, lw * 0.72, true)
			canvas.draw_arc(c, half * 0.32, tilt - spin + PI, tilt - spin + TAU, 16, base.lightened(0.35), lw * 0.55, true)
			canvas.draw_circle(c, half * 0.17, Color(1.0, 1.0, 1.0, 0.9))
			for i in range(3):
				var pa: float = -spin + float(i) * TAU / 3.0
				canvas.draw_circle(c + Vector2(cos(pa), sin(pa)) * half * 0.40, half * 0.055, Color(1.0, 1.0, 1.0, 0.85))
		_:
			canvas.draw_circle(c, half * 0.32, light_c)
