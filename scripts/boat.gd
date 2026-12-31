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
var _prev_global_pos: Vector2 = Vector2.ZERO
var _hero_portrait: Texture2D = null
var _hero_portrait_key: String = ""
var _ellipse_buf: PackedVector2Array = PackedVector2Array()
var _ellipse_cos: PackedFloat32Array = PackedFloat32Array()
var _ellipse_sin: PackedFloat32Array = PackedFloat32Array()
const ELLIPSE_SEG := 12
var _font: Font = null
var _pal_shadow: Color = Color(0.06, 0.18, 0.29, 0.18)
var _pal_foam: Color = Color("#EBF8FF")
var _pal_text: Color = Color("#0E1C2A")
var _hull_speed: PackedVector2Array = PackedVector2Array()
var _stripe_speed: PackedVector2Array = PackedVector2Array()
var _hull_sail: PackedVector2Array = PackedVector2Array()
var _stripe_sail: PackedVector2Array = PackedVector2Array()
var _sail_main: PackedVector2Array = PackedVector2Array()
var _sail_left: PackedVector2Array = PackedVector2Array()
var _hull_sloop: PackedVector2Array = PackedVector2Array()
var _stripe_sloop: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_prev_global_pos = global_position
	_cache_visuals()


## Спящий режим для лодок дальше 1650 px (кроме лодки игрока): без видимости и тиков.
func set_sleeping(sleeping: bool) -> void:
	var want_vis: bool = not sleeping
	if visible != want_vis:
		visible = want_vis
	if is_physics_processing() == sleeping:
		set_physics_process(not sleeping)
	if is_processing() == sleeping:
		set_process(not sleeping)


func _cache_visuals() -> void:
	var pal: Dictionary = WorldData.palette()
	_pal_shadow = pal["shadow"] as Color
	_pal_foam = pal["foam"] as Color
	_pal_text = pal["text"] as Color
	_font = ThemeDB.fallback_font
	_ellipse_buf.resize(ELLIPSE_SEG)
	_ellipse_cos.resize(ELLIPSE_SEG)
	_ellipse_sin.resize(ELLIPSE_SEG)
	var ei: int = 0
	while ei < ELLIPSE_SEG:
		var ea: float = TAU * float(ei) / float(ELLIPSE_SEG)
		_ellipse_cos[ei] = cos(ea)
		_ellipse_sin[ei] = sin(ea)
		ei += 1
	_hull_speed = PackedVector2Array([
		Vector2(52, 0), Vector2(30, -15), Vector2(-32, -16), Vector2(-47, -8),
		Vector2(-47, 8), Vector2(-32, 16), Vector2(30, 15)
	])
	_stripe_speed = PackedVector2Array([Vector2(36, 0), Vector2(19, -9), Vector2(-31, -8), Vector2(-31, 8), Vector2(19, 9)])
	_hull_sail = PackedVector2Array([
		Vector2(44, 0), Vector2(24, -18), Vector2(-25, -17), Vector2(-39, 0),
		Vector2(-25, 17), Vector2(24, 18)
	])
	_stripe_sail = PackedVector2Array([Vector2(30, 0), Vector2(15, -10), Vector2(-22, -9), Vector2(-22, 9), Vector2(15, 10)])
	_sail_main = PackedVector2Array([Vector2(-1, -43), Vector2(24, -10), Vector2(-1, -12)])
	_sail_left = PackedVector2Array([Vector2(-7, -39), Vector2(-26, -10), Vector2(-7, -12)])
	_hull_sloop = PackedVector2Array([
		Vector2(39, 0), Vector2(22, -17), Vector2(-25, -16), Vector2(-35, 0),
		Vector2(-25, 16), Vector2(22, 17)
	])
	_stripe_sloop = PackedVector2Array([Vector2(24, 0), Vector2(11, -9), Vector2(-20, -8), Vector2(-20, 8), Vector2(11, 9)])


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
	_prev_global_pos = global_position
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
		var spd_sq: float = velocity.length_squared()
		if spd_sq > 144.0:
			heading = lerp_angle(heading, velocity.angle(), clampf(delta * (4.6 if type_id == "speed" else 3.4), 0.0, 1.0))
		if spd_sq > 784.0:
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
			spd_sq = velocity.length_squared()
		wake_timer -= delta
		if spd_sq > 4900.0 and wake_timer <= 0.0:
			wake_timer = 0.08 if type_id == "speed" else 0.13
			var vdir: Vector2 = velocity.normalized()
			var back: Vector2 = -vdir
			var side_v: Vector2 = Vector2(-vdir.y, vdir.x)
			var wlife: float = 0.85 if type_id == "speed" else 0.65
			wake.append({
				"base": global_position + back * 32.0,
				"side": side_v,
				"life": wlife, "life_max": wlife,
				"radius": 15.0 if type_id == "speed" else 12.0
			})
			if wake.size() > 18:
				wake.pop_front()
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 210.0 * delta)
	# Игрок в лодке двигается в том же физическом такте, что и лодка:
	# без отставания на тик камера и чубрик остаются синхронными с корпусом.
	if game.player != null and game.player.in_boat and game.player.active_boat == self:
		game.player.global_position = global_position
	_redraw_accum += delta
	var active: bool = boarded or not wake.is_empty() or velocity.length_squared() > 1.0
	var interval: float = 0.015 if active else 0.05
	if _redraw_accum >= interval:
		_redraw_accum = 0.0
		queue_redraw()


func _update_wake(delta: float) -> void:
	var i: int = wake.size() - 1
	while i >= 0:
		var w: Dictionary = wake[i]
		w["life"] = float(w["life"]) - delta
		if float(w["life"]) <= 0.0:
			wake.remove_at(i)
		i -= 1


func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	if _ellipse_buf.size() != ELLIPSE_SEG:
		_ellipse_buf.resize(ELLIPSE_SEG)
	var i: int = 0
	while i < ELLIPSE_SEG:
		_ellipse_buf[i] = Vector2(center.x + _ellipse_cos[i] * rx, center.y + _ellipse_sin[i] * ry)
		i += 1
	draw_colored_polygon(_ellipse_buf, color)


func _draw_wake_side(lp: Vector2, side_v: Vector2, spread: float, side: float, rad: float, t: float) -> void:
	var c: Color = _pal_foam
	c.a = t * (0.52 if side > 0.0 else 0.32)
	var p: Vector2 = lp + side_v * spread * side
	_ellipse(p, rad * (1.15 - t * 0.35), rad * 0.46, c)


func _draw() -> void:
	if _hull_sloop.is_empty():
		_cache_visuals()
	var bob: float = sin(bob_time * 2.4) * 2.2
	_ellipse(Vector2(4.0, 13.0), 37.0 * size_scale, 15.0 * size_scale, Color(_pal_shadow.r, _pal_shadow.g, _pal_shadow.b, _pal_shadow.a * 0.55))
	# V-образный пенный след: две расходящиеся линии из рассекающих воду овалов.
	# Мировые точки следа пересчитываются от интерполированной позиции корпуса,
	# чтобы пена не дрожала между физическими тактами.
	var render_pos: Vector2 = _prev_global_pos.lerp(global_position, Engine.get_physics_interpolation_fraction())
	for w in wake:
		var t: float = clampf(float(w["life"]) / float(w["life_max"]), 0.0, 1.0)
		var age: float = 1.0 - t
		var lp: Vector2 = (w["base"] as Vector2) - render_pos
		var side_v: Vector2 = w["side"] as Vector2
		var rad: float = float(w["radius"])
		var spread: float = 10.0 + age * 54.0
		_draw_wake_side(lp, side_v, spread, 1.0, rad, t)
		_draw_wake_side(lp, side_v, spread, -0.65, rad, t)
		var core: Color = _pal_foam
		core.a = t * 0.28
		_ellipse(lp, rad * 0.55, rad * 0.34, core)
	draw_set_transform(Vector2(0.0, bob), heading, Vector2(size_scale, size_scale))
	if type_id == "speed":
		draw_colored_polygon(_hull_speed, accent_color)
		draw_colored_polygon(_stripe_speed, accent_color.lightened(0.42))
		draw_rect(Rect2(-12, -8, 20, 16), accent_color.darkened(0.25))
		draw_circle(Vector2(36, -15), 3.0, Color("#FFFFFF"))
		draw_circle(Vector2(36, 15), 3.0, Color("#FFFFFF"))
	elif type_id == "sail":
		draw_colored_polygon(_hull_sail, accent_color.darkened(0.08))
		draw_colored_polygon(_stripe_sail, accent_color.lightened(0.32))
		draw_line(Vector2(-4, -4), Vector2(-4, -45), Color("#E8F4FF"), 3.0, false)
		draw_colored_polygon(_sail_main, Color("#F4FBFF"))
		draw_colored_polygon(_sail_left, Color("#CBE6FF"))
	else:
		draw_colored_polygon(_hull_sloop, accent_color)
		draw_colored_polygon(_stripe_sloop, accent_color.lightened(0.38))
		draw_line(Vector2(1, 0), Vector2(-20, 0), accent_color.darkened(0.25), 3.0, false)
		draw_line(Vector2(-12, -7), Vector2(8, 0), Color("#F4FBFF"), 2.0, false)
		draw_line(Vector2(-12, 7), Vector2(8, 0), Color("#F4FBFF"), 2.0, false)
	if boarded and game != null:
		var bp: Player = game.player
		if bp != null:
			ChubrikVisuals.draw_chubrik(self, Vector2(-2.0, 4.0), 0.58, bp.selected_hero, Vector2.RIGHT, bob_time, bp.active_mode(), bp.combo_index, bp.attack_anim, 0.30, bp.hit_flash)
		draw_line(Vector2(13, -3), Vector2(28, -12), Color("#E8F4FF"), 3.0, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if boarded and game != null:
		draw_string(_font if _font != null else ThemeDB.fallback_font, Vector2(-80, -48), display_name, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 13, _pal_text)
