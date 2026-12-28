class_name FxLayer
extends Node2D

## Лёгкий процедурный слой эффектов: частицы, кольца, удары, молнии, цифры урона.

const MAX_PARTICLES := 45
const MAX_NUMBERS := 16
const MAX_RINGS := 32
const MAX_SLASHES := 32
const MAX_BOLTS := 24

var game: SkySeaMain
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var time: float = 0.0
var was_active: bool = false


func setup(main_ref: SkySeaMain) -> void:
	game = main_ref
	rng.randomize()
	# Слой спит, пока нет активных эффектов: не тратит кадры в _process и не рисуется.
	set_process(false)
	visible = false


func _wake() -> void:
	if not is_processing():
		set_process(true)
	if not visible:
		visible = true
	queue_redraw()


func wake() -> void:
	_wake()


func spawn_burst(pos: Vector2, color: Color, count: int = 12, speed: float = 220.0, radius: float = 4.5) -> void:
	_wake()
	for i in range(count):
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(speed * 0.35, speed)
		var life: float = rng.randf_range(0.28, 0.62)
		# Жёсткий предел пула: переиспользуем слоты, удаляя самые старые частицы.
		if particles.size() >= MAX_PARTICLES:
			particles.pop_front()
		particles.append({
			"pos": pos + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"color": color,
			"life": life,
			"life_max": life,
			"radius": radius * rng.randf_range(0.65, 1.25)
		})


func spawn_ring(pos: Vector2, color: Color, radius: float = 130.0, life: float = 0.34) -> void:
	_wake()
	if rings.size() >= MAX_RINGS:
		rings.pop_front()
	rings.append({"pos": pos, "color": color, "radius": radius, "life": life, "life_max": life})


func spawn_slash(pos: Vector2, angle: float, color: Color, radius: float = 130.0, arc: float = 1.2, life: float = 0.22) -> void:
	_wake()
	if slashes.size() >= MAX_SLASHES:
		slashes.pop_front()
	slashes.append({
		"pos": pos, "angle": angle, "color": color, "radius": radius,
		"arc": arc, "life": life, "life_max": life
	})


func spawn_bolt(from: Vector2, to: Vector2, color: Color, life: float = 0.24) -> void:
	_wake()
	if bolts.size() >= MAX_BOLTS:
		bolts.pop_front()
	bolts.append({
		"from": from, "to": to, "color": color, "life": life, "life_max": life,
		"seed": rng.randf_range(0.0, 10.0)
	})


func spawn_damage(pos: Vector2, amount: float, color: Color = Color.WHITE, crit: bool = false) -> void:
	_wake()
	# Не более 16 цифр урона одновременно: старые вытесняются.
	if numbers.size() >= MAX_NUMBERS:
		numbers.pop_front()
	numbers.append({
		"pos": pos + Vector2(rng.randf_range(-14.0, 14.0), -22.0),
		"text": str(int(round(amount))),
		"color": color,
		"life": 0.78,
		"life_max": 0.78,
		"crit": crit
	})


func _process(delta: float) -> void:
	time += delta
	_update_particles(delta)
	_update_rings(delta)
	_update_slashes(delta)
	_update_bolts(delta)
	_update_numbers(delta)
	var active: bool = not (particles.is_empty() and rings.is_empty() and slashes.is_empty() and bolts.is_empty() and numbers.is_empty())
	var has_proj: bool = game != null and not game.projectiles.is_empty()
	if active or has_proj or was_active:
		queue_redraw()
	was_active = active or has_proj
	if not was_active:
		# Эффектов больше нет — засыпаем до следующего спавна.
		set_process(false)
		visible = false


func _update_particles(delta: float) -> void:
	var i: int = particles.size() - 1
	while i >= 0:
		var p: Dictionary = particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
		else:
			var pos: Vector2 = p["pos"] as Vector2
			var vel: Vector2 = p["vel"] as Vector2
			vel = vel.move_toward(Vector2.ZERO, 280.0 * delta)
			pos += vel * delta
			p["pos"] = pos
			p["vel"] = vel
			particles[i] = p
		i -= 1


func _update_rings(delta: float) -> void:
	var i: int = rings.size() - 1
	while i >= 0:
		var r: Dictionary = rings[i]
		r["life"] = float(r["life"]) - delta
		if float(r["life"]) <= 0.0:
			rings.remove_at(i)
		else:
			rings[i] = r
		i -= 1


func _update_slashes(delta: float) -> void:
	var i: int = slashes.size() - 1
	while i >= 0:
		var s: Dictionary = slashes[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			slashes.remove_at(i)
		else:
			slashes[i] = s
		i -= 1


func _update_bolts(delta: float) -> void:
	var i: int = bolts.size() - 1
	while i >= 0:
		var b: Dictionary = bolts[i]
		b["life"] = float(b["life"]) - delta
		if float(b["life"]) <= 0.0:
			bolts.remove_at(i)
		else:
			bolts[i] = b
		i -= 1


func _update_numbers(delta: float) -> void:
	var i: int = numbers.size() - 1
	while i >= 0:
		var n: Dictionary = numbers[i]
		n["life"] = float(n["life"]) - delta
		if float(n["life"]) <= 0.0:
			numbers.remove_at(i)
		else:
			var pos: Vector2 = n["pos"] as Vector2
			pos.y -= 54.0 * delta
			n["pos"] = pos
			numbers[i] = n
		i -= 1


func _draw() -> void:
	if game != null and is_instance_valid(game):
		for proj in game.projectiles:
			var ppos: Vector2 = proj["pos"] as Vector2
			var pcol: Color = proj["color"] as Color
			var prad: float = float(proj.get("radius", 18.0))
			var glow: Color = pcol
			glow.a = 0.24
			draw_circle(ppos, prad * 1.9, glow)
			draw_circle(ppos, prad, pcol)
			var core: Color = pcol.lightened(0.45)
			draw_circle(ppos + Vector2(-prad * 0.25, -prad * 0.25), prad * 0.38, core)
	for r in rings:
		var t: float = 1.0 - float(r["life"]) / float(r["life_max"])
		var col: Color = r["color"] as Color
		col.a = (1.0 - t) * 0.9
		var radius: float = float(r["radius"]) * (0.25 + 0.75 * t)
		draw_arc(r["pos"] as Vector2, radius, 0.0, TAU, 36, col, 5.0 * (1.0 - t * 0.6), true)
	for s in slashes:
		var t2: float = 1.0 - float(s["life"]) / float(s["life_max"])
		var col2: Color = s["color"] as Color
		col2.a = (1.0 - t2) * 0.95
		var pos: Vector2 = s["pos"] as Vector2
		var ang: float = float(s["angle"])
		var arc: float = float(s["arc"])
		var radius2: float = float(s["radius"]) * (0.7 + 0.35 * t2)
		draw_arc(pos, radius2, ang - arc * 0.5, ang + arc * 0.5, 20, col2, 9.0 * (1.0 - t2 * 0.5), true)
		draw_arc(pos, radius2 * 0.82, ang - arc * 0.35, ang + arc * 0.35, 16, col2, 3.5, true)
	for b in bolts:
		var t3: float = 1.0 - float(b["life"]) / float(b["life_max"])
		var col3: Color = b["color"] as Color
		col3.a = 1.0 - t3 * 0.65
		var from: Vector2 = b["from"] as Vector2
		var to: Vector2 = b["to"] as Vector2
		var seed_v: float = float(b.get("seed", 1.0))
		var prev: Vector2 = from
		var segs: int = 5
		for k in range(1, segs + 1):
			var f: float = float(k) / float(segs)
			var p: Vector2 = from.lerp(to, f)
			if k < segs:
				p += Vector2(sin(seed_v + float(k) * 2.3), cos(seed_v * 1.7 + float(k) * 1.9)) * 14.0
			draw_line(prev, p, col3, 5.0, true)
			prev = p
		draw_circle(to, 13.0, col3)
	for n in numbers:
		var t4: float = 1.0 - float(n["life"]) / float(n["life_max"])
		var col4: Color = n["color"] as Color
		col4.a = 1.0 - t4 * 0.85
		var fsize: int = 29 if bool(n["crit"]) else 22
		var f: Font = ThemeDB.fallback_font
		draw_string(f, (n["pos"] as Vector2) + Vector2(-40.0, 0.0), String(n["text"]), HORIZONTAL_ALIGNMENT_CENTER, 80.0, fsize, col4)
	for p in particles:
		var alpha: float = clampf(float(p["life"]) / float(p["life_max"]), 0.0, 1.0)
		var c: Color = p["color"] as Color
		c.a = alpha
		draw_circle(p["pos"] as Vector2, float(p["radius"]) * (0.4 + alpha * 0.6), c)
