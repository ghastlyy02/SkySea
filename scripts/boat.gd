class_name Boat
extends Node2D

## Лодка игрока: инерция, поворот корпуса, пенный след и три типа судов.

var game: SkySeaMain
var type_id: String = "sloop"
var display_name: String = "Шлюпка"
var max_speed: float = 270.0
var max_hp: float = 100.0
var hp: float = 100.0
var size_scale: float = 1.0
var accent_color: Color = Color("#0B67A3")
var boarded: bool = false
var velocity: Vector2 = Vector2.ZERO
var heading: float = 0.0
var bob_time: float = 0.0
var wake: Array[Dictionary] = []
var wake_timer: float = 0.0
var _redraw_accum: float = 0.0
var _hero_portrait: Texture2D = null
var _hero_portrait_key: String = ""


func _refresh_hero_portrait() -> void:
	var key: String = "izumi"
	if game != null and game.player != null:
		key = Player.normalize_hero(game.player.selected_hero)
	if _hero_portrait_key == key and (_hero_portrait != null or not ResourceLoader.exists("res://assets/hero_%s.png" % key)):
		return
	_hero_portrait_key = key
	_hero_portrait = null
	var path: String = "res://assets/hero_%s.png" % key
	if ResourceLoader.exists(path):
		_hero_portrait = load(path) as Texture2D


static func all_types() -> Array[Dictionary]:
	return [
		{"id": "sloop", "name": "Шлюпка", "price": 0, "speed": 270.0, "hp": 100.0, "color": Color("#0B67A3"), "desc": "Бесплатная базовая лодка."},
		{"id": "sail", "name": "Парусный шлюп", "price": 1000, "speed": 365.0, "hp": 180.0, "color": Color("#2878B8"), "desc": "Быстрее и прочнее, с парусом."},
		{"id": "speed", "name": "Скоростной катер", "price": 5000, "speed": 485.0, "hp": 150.0, "color": Color("#1599A8"), "desc": "Максимальная скорость и длинный пенный след."}
	]


static func type_info(wanted: String) -> Dictionary:
	for info in all_types():
		if String(info["id"]) == wanted:
			return info
	return all_types()[0]


func setup(main_ref: SkySeaMain, wanted_type: String) -> void:
	game = main_ref
	var info: Dictionary = type_info(wanted_type)
	type_id = String(info["id"])
	display_name = String(info["name"])
	max_speed = float(info["speed"])
	max_hp = float(info["hp"])
	hp = max_hp
	accent_color = info["color"] as Color
	size_scale = 1.12 if type_id == "speed" else (1.06 if type_id == "sail" else 1.0)
	z_index = 1
	queue_redraw()


func _read_input() -> Vector2:
	var v: Vector2 = Vector2.ZERO
	if game != null and game.hud != null:
		v += game.hud.get_move_vector()
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	if v.length() > 1.0:
		v = v.normalized()
	return v


func _physics_process(delta: float) -> void:
	bob_time += delta
	_update_wake(delta)
	if game == null:
		return
	if boarded and not game.is_modal_open():
		var inp: Vector2 = _read_input()
		var desired: Vector2 = Vector2.ZERO
		if inp.length() > 0.08:
			desired = inp.limit_length(1.0) * max_speed
		var accel: float = 360.0 if type_id != "speed" else 520.0
		velocity = velocity.move_toward(desired, accel * delta)
		if velocity.length() > 12.0:
			heading = lerp_angle(heading, velocity.angle(), clampf(delta * (4.6 if type_id == "speed" else 3.4), 0.0, 1.0))
		if velocity.length() > 28.0:
			var next_pos: Vector2 = global_position + velocity * delta
			if not game.is_on_land(next_pos):
				global_position = next_pos
			else:
				var slide_x: Vector2 = global_position + Vector2(velocity.x * delta, 0.0)
				var slide_y: Vector2 = global_position + Vector2(0.0, velocity.y * delta)
				if not game.is_on_land(slide_x):
					global_position = slide_x
					velocity.y *= 0.45
				elif not game.is_on_land(slide_y):
					global_position = slide_y
					velocity.x *= 0.45
				else:
					velocity *= 0.3
		wake_timer -= delta
		if velocity.length() > 70.0 and wake_timer <= 0.0:
			wake_timer = 0.065 if type_id == "speed" else 0.11
			var vdir: Vector2 = velocity.normalized()
			var back: Vector2 = -vdir
			var side_v: Vector2 = Vector2(-vdir.y, vdir.x)
			var wlife: float = 0.95 if type_id == "speed" else 0.7
			wake.append({
				"base": global_position + back * 32.0,
				"side": side_v,
				"life": wlife, "life_max": wlife,
				"radius": 15.0 if type_id == "speed" else 12.0
			})
			if wake.size() > 30:
				wake.pop_front()
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 210.0 * delta)
	_redraw_accum += delta
	if _redraw_accum >= 0.1:
		_redraw_accum = 0.0
		queue_redraw()


func _update_wake(delta: float) -> void:
	var i: int = wake.size() - 1
	while i >= 0:
		var w: Dictionary = wake[i]
		w["life"] = float(w["life"]) - delta
		if float(w["life"]) <= 0.0:
			wake.remove_at(i)
		else:
			wake[i] = w
		i -= 1


func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(20):
		var a: float = TAU * float(i) / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw() -> void:
	var pal: Dictionary = WorldData.palette()
	var bob: float = sin(bob_time * 2.4) * 2.2
	var shadow_col: Color = pal["shadow"]
	_ellipse(Vector2(4.0, 13.0), 37.0 * size_scale, 15.0 * size_scale, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.55))
	var foam: Color = pal["foam"]
	# V-образный пенный след: две расходящиеся линии из рассекающих воду овалов.
	for w in wake:
		var t: float = clampf(float(w["life"]) / float(w["life_max"]), 0.0, 1.0)
		var age: float = 1.0 - t
		var lp: Vector2 = (w["base"] as Vector2) - global_position
		var side_v: Vector2 = w["side"] as Vector2
		var rad: float = float(w["radius"])
		var spread: float = 10.0 + age * 54.0
		for side in [1.0, -0.65]:
			var c: Color = foam
			c.a = t * (0.52 if float(side) > 0.0 else 0.32)
			var p: Vector2 = lp + side_v * spread * float(side)
			_ellipse(p, rad * (1.15 - t * 0.35), rad * 0.46, c)
		var core: Color = foam
		core.a = t * 0.28
		_ellipse(lp, rad * 0.55, rad * 0.34, core)
	draw_set_transform(Vector2(0.0, bob), heading, Vector2(size_scale, size_scale))
	if type_id == "speed":
		var hull: PackedVector2Array = PackedVector2Array([
			Vector2(52, 0), Vector2(30, -15), Vector2(-32, -16), Vector2(-47, -8),
			Vector2(-47, 8), Vector2(-32, 16), Vector2(30, 15)
		])
		draw_colored_polygon(hull, accent_color)
		var stripe: Color = accent_color.lightened(0.42)
		draw_colored_polygon(PackedVector2Array([Vector2(36, 0), Vector2(19, -9), Vector2(-31, -8), Vector2(-31, 8), Vector2(19, 9)]), stripe)
		draw_rect(Rect2(-12, -8, 20, 16), accent_color.darkened(0.25))
		draw_circle(Vector2(36, -15), 3.0, Color("#FFFFFF"))
		draw_circle(Vector2(36, 15), 3.0, Color("#FFFFFF"))
	elif type_id == "sail":
		var hull2: PackedVector2Array = PackedVector2Array([
			Vector2(44, 0), Vector2(24, -18), Vector2(-25, -17), Vector2(-39, 0),
			Vector2(-25, 17), Vector2(24, 18)
		])
		draw_colored_polygon(hull2, accent_color.darkened(0.08))
		draw_colored_polygon(PackedVector2Array([Vector2(30, 0), Vector2(15, -10), Vector2(-22, -9), Vector2(-22, 9), Vector2(15, 10)]), accent_color.lightened(0.32))
		draw_line(Vector2(-4, -4), Vector2(-4, -45), Color("#E8F4FF"), 3.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-1, -43), Vector2(24, -10), Vector2(-1, -12)]), Color("#F4FBFF"))
		draw_colored_polygon(PackedVector2Array([Vector2(-7, -39), Vector2(-26, -10), Vector2(-7, -12)]), Color("#CBE6FF"))
	else:
		var hull3: PackedVector2Array = PackedVector2Array([
			Vector2(39, 0), Vector2(22, -17), Vector2(-25, -16), Vector2(-35, 0),
			Vector2(-25, 16), Vector2(22, 17)
		])
		draw_colored_polygon(hull3, accent_color)
		draw_colored_polygon(PackedVector2Array([Vector2(24, 0), Vector2(11, -9), Vector2(-20, -8), Vector2(-20, 8), Vector2(11, 9)]), accent_color.lightened(0.38))
		draw_line(Vector2(1, 0), Vector2(-20, 0), accent_color.darkened(0.25), 3.0, true)
		draw_line(Vector2(-12, -7), Vector2(8, 0), Color("#F4FBFF"), 2.0, true)
		draw_line(Vector2(-12, 7), Vector2(8, 0), Color("#F4FBFF"), 2.0, true)
	if boarded and game != null:
		_refresh_hero_portrait()
		if _hero_portrait != null:
			var ts: Vector2 = _hero_portrait.get_size()
			var hh: float = 46.0
			var hw: float = hh * ts.x / maxf(ts.y, 1.0)
			if hw > 60.0:
				hw = 60.0
				hh = hw * ts.y / maxf(ts.x, 1.0)
			draw_texture_rect(_hero_portrait, Rect2(-2.0 - hw * 0.5, -3.0 - hh, hw, hh), false)
		else:
			var pcol: Color = Color("#2F6F9E")
			if game.player != null:
				pcol = game.player.hero_accent_color()
			draw_circle(Vector2(-2, -1), 10.0, pcol)
			draw_circle(Vector2(-2, -7), 7.0, Color("#F2C9A0"))
		draw_line(Vector2(13, -3), Vector2(28, -12), Color("#E8F4FF"), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if boarded and game != null:
		draw_string(ThemeDB.fallback_font, Vector2(-80, -48), display_name, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 13, pal["text"] as Color)
