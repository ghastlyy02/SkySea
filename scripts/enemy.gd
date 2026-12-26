class_name Enemy
extends CharacterBody2D

## Процедурный враг/босс: преследование, телеграф атаки, урон, оглушение и замедление.

var game: SkySeaMain
var kind: String = "bandit"
var display_name: String = "Враг"
var level: int = 1
var is_boss: bool = false
var island_id: String = ""
var max_hp: float = 80.0
var hp: float = 80.0
var move_speed: float = 120.0
var damage: float = 12.0
var attack_range: float = 62.0
var aggro_range: float = 450.0
var attack_timer: float = 0.0
var attack_windup: float = 0.0
var attack_cooldown: float = 1.35
var stun_timer: float = 0.0
var slow_timer: float = 0.0
var flash_timer: float = 0.0
var knockback_vel: Vector2 = Vector2.ZERO
var bob_time: float = 0.0
var facing: Vector2 = Vector2.RIGHT
var dead: bool = false
var body_radius: float = 27.0
var base_color: Color = Color("#8A5A44")


func setup(main_ref: SkySeaMain, data: Dictionary, island: Dictionary, spawn_pos: Vector2) -> void:
	game = main_ref
	kind = String(data.get("kind", "bandit"))
	display_name = String(data.get("name", "Враг"))
	level = int(data.get("level", 1))
	is_boss = bool(data.get("boss", false)) or String(data.get("kind", "")).contains("_king") or String(data.get("kind", "")) in ["blade_captain", "yeti", "sawyer", "vice_admiral", "greybeard", "warden", "chief_warden", "swan", "magma_admiral", "depth_lord", "thunderer", "cyborg"]
	island_id = String(island.get("id", ""))
	global_position = spawn_pos
	body_radius = 42.0 if is_boss else 26.0
	max_hp = (52.0 + float(level) * 13.0) * (5.2 if is_boss else 1.0)
	hp = max_hp
	move_speed = 96.0 + minf(float(level) * 0.22, 70.0) + (18.0 if is_boss else 0.0)
	damage = (8.0 + float(level) * 0.62) * (1.65 if is_boss else 1.0)
	attack_range = 78.0 if is_boss else 58.0
	aggro_range = 620.0 if is_boss else 430.0
	attack_cooldown = 1.75 if is_boss else 1.35
	base_color = _kind_color(kind)
	z_index = 2
	queue_redraw()


func _kind_color(k: String) -> Color:
	if k.contains("gorilla") or k == "monkey":
		return Color("#7B5238")
	if k.contains("snow") or k == "yeti" or k == "snowman":
		return Color("#DCEAF5")
	if k.contains("pirate") or k.contains("brute") or k.contains("blade"):
		return Color("#8A3F38")
	if k.contains("desert"):
		return Color("#C28A42")
	if k.contains("sky") or k.contains("thunder"):
		return Color("#7E6BC4")
	if k.contains("prison") or k.contains("warden") or k == "swan":
		return Color("#5D656D")
	if k.contains("lava") or k.contains("magma"):
		return Color("#C64A2A")
	if k.contains("reef") or k.contains("depth"):
		return Color("#2A89A8")
	if k.contains("hydro") or k.contains("fountain"):
		return Color("#4BA6C2")
	if k == "cyborg" or k == "sawyer":
		return Color("#637C92")
	if k == "gladiator":
		return Color("#A66A45")
	if k == "dark_master" or k == "shadow":
		return Color("#4B3C66")
	return Color("#8B5E4A")


func _element_color(element: String) -> Color:
	match element:
		"fire":
			return Color("#FF8A3D")
		"ice":
			return Color("#8FE3FF")
		"light":
			return Color("#FFE680")
		"magma":
			return Color("#FF5B2E")
		"thunder":
			return Color("#B48CFF")
		"portal":
			return Color("#8C7BFF")
		"wind":
			return Color("#B8E2FF")
		_:
			return Color("#FFFFFF")


func _physics_process(delta: float) -> void:
	bob_time += delta
	if flash_timer > 0.0:
		flash_timer -= delta
	if stun_timer > 0.0:
		stun_timer -= delta
	if slow_timer > 0.0:
		slow_timer -= delta
	if attack_timer > 0.0:
		attack_timer -= delta
	if dead or game == null:
		queue_redraw()
		return
	if game.is_modal_open():
		queue_redraw()
		return
	if attack_windup > 0.0:
		attack_windup -= delta
		if attack_windup <= 0.0:
			_perform_attack()
	if knockback_vel.length() > 8.0:
		var next_kb: Vector2 = global_position + knockback_vel * delta
		if game.is_on_land(next_kb):
			global_position = next_kb
		knockback_vel = knockback_vel.move_toward(Vector2.ZERO, 720.0 * delta)
	if stun_timer > 0.0:
		velocity = Vector2.ZERO
		queue_redraw()
		return
	var pl: Player = game.player
	if pl == null or pl.in_boat:
		velocity = Vector2.ZERO
		queue_redraw()
		return
	var to_player: Vector2 = pl.global_position - global_position
	var dist: float = to_player.length()
	if dist > 0.01:
		facing = to_player / dist
	if dist < aggro_range and not pl.is_flying():
		if dist > attack_range:
			var spd: float = move_speed * (0.55 if slow_timer > 0.0 else 1.0)
			var desired_vel: Vector2 = facing * spd
			var next_pos: Vector2 = global_position + desired_vel * delta
			if game.is_on_land(next_pos):
				velocity = desired_vel
				global_position = next_pos
			else:
				var step_x: Vector2 = global_position + Vector2(desired_vel.x * delta, 0.0)
				var step_y: Vector2 = global_position + Vector2(0.0, desired_vel.y * delta)
				if game.is_on_land(step_x):
					global_position = step_x
				elif game.is_on_land(step_y):
					global_position = step_y
				velocity = Vector2.ZERO
		else:
			velocity = Vector2.ZERO
			if attack_timer <= 0.0 and attack_windup <= 0.0:
				attack_timer = attack_cooldown
				attack_windup = 0.46 if is_boss else 0.30
	else:
		velocity = Vector2.ZERO
	queue_redraw()


func _perform_attack() -> void:
	if game == null or dead:
		return
	var pl: Player = game.player
	if pl == null or pl.in_boat:
		return
	var reach: float = 155.0 if is_boss else 76.0
	if pl.global_position.distance_to(global_position) <= reach:
		pl.take_damage(damage, global_position)
	if is_boss:
		game.fx.spawn_ring(global_position, base_color.lightened(0.35), 155.0, 0.38)
		game.fx.spawn_burst(global_position, base_color, 16, 260.0)
	else:
		game.fx.spawn_slash(global_position + facing * 30.0, facing.angle(), Color("#FFD0C0"), 66.0, 0.9, 0.2)


func take_damage(amount: float, element: String = "physical", knockback: Vector2 = Vector2.ZERO, slow: float = 0.0, stun: float = 0.0) -> void:
	if dead:
		return
	var dmg: float = maxf(1.0, amount)
	hp -= dmg
	flash_timer = 0.16
	if slow > 0.0:
		slow_timer = maxf(slow_timer, slow)
	if stun > 0.0:
		stun_timer = maxf(stun_timer, stun)
	if knockback.length() > 0.0:
		knockback_vel += knockback.limit_length(520.0)
	if game != null:
		game.fx.spawn_damage(global_position + Vector2(0.0, -body_radius * 1.6), dmg, _element_color(element), is_boss or dmg > 45.0)
		game.fx.spawn_burst(global_position, _element_color(element), 7, 170.0)
	if hp <= 0.0:
		_die()
	else:
		queue_redraw()


func _die() -> void:
	if dead:
		return
	dead = true
	if game != null:
		game.on_enemy_killed(self)
	queue_free()


func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(18):
		var a: float = TAU * float(i) / 18.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw() -> void:
	var pal: Dictionary = WorldData.palette(game.dark_mode if game != null else false)
	var scale_factor: float = 1.42 if is_boss else 1.0
	var bob: float = sin(bob_time * (2.4 if is_boss else 3.1)) * (2.6 if is_boss else 1.6)
	var shadow_col: Color = pal["shadow"]
	_ellipse(Vector2(0, body_radius * 0.72), body_radius * 1.0, body_radius * 0.42, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.65))
	var col: Color = base_color
	if flash_timer > 0.0:
		col = col.lightened(0.55)
	var body_y: float = -body_radius * 0.15 + bob
	# Силуэты по типу врага
	if kind.contains("monkey") or kind.contains("gorilla"):
		_ellipse(Vector2(0, body_y + 4.0), body_radius * 0.92, body_radius * 0.95 * scale_factor, col)
		draw_circle(Vector2(-body_radius * 0.8, body_y - body_radius * 0.4), body_radius * 0.28, col.darkened(0.08))
		draw_circle(Vector2(body_radius * 0.8, body_y - body_radius * 0.4), body_radius * 0.28, col.darkened(0.08))
		draw_circle(Vector2(0, body_y - body_radius * 0.35), body_radius * 0.62, col.lightened(0.16))
		draw_circle(Vector2(-body_radius * 0.22, body_y - body_radius * 0.42), body_radius * 0.08, Color("#17232E"))
		draw_circle(Vector2(body_radius * 0.22, body_y - body_radius * 0.42), body_radius * 0.08, Color("#17232E"))
		draw_arc(Vector2(0, body_y - body_radius * 0.15), body_radius * 0.26, 0.15, PI - 0.15, 10, Color("#2E1A12"), 2.2, true)
	elif kind == "snowman":
		draw_circle(Vector2(0, body_y + body_radius * 0.55), body_radius * 0.85, col)
		draw_circle(Vector2(0, body_y - body_radius * 0.15), body_radius * 0.62, col.lightened(0.15))
		draw_circle(Vector2(-body_radius * 0.2, body_y - body_radius * 0.28), body_radius * 0.07, Color("#1A2632"))
		draw_circle(Vector2(body_radius * 0.2, body_y - body_radius * 0.28), body_radius * 0.07, Color("#1A2632"))
		draw_colored_polygon(PackedVector2Array([Vector2(0, body_y - body_radius * 0.16), Vector2(body_radius * 0.45, body_y - body_radius * 0.05), Vector2(0, body_y - body_radius * 0.03)]), Color("#F08A3C"))
	elif kind.contains("reef") or kind.contains("depth") or kind == "swan":
		_ellipse(Vector2(0, body_y + 2.0), body_radius * 0.95, body_radius * 0.72, col)
		draw_colored_polygon(PackedVector2Array([Vector2(-body_radius * 0.7, body_y), Vector2(-body_radius * 1.65, body_y - body_radius * 0.55), Vector2(-body_radius * 1.4, body_y + body_radius * 0.18)]), col.lightened(0.22))
		draw_colored_polygon(PackedVector2Array([Vector2(-body_radius * 0.7, body_y + 4.0), Vector2(-body_radius * 1.55, body_y + body_radius * 0.65), Vector2(-body_radius * 1.2, body_y + body_radius * 0.18)]), col.darkened(0.12))
		draw_circle(Vector2(body_radius * 0.35, body_y - body_radius * 0.42), body_radius * 0.22, Color("#F4FBFF"))
		draw_circle(Vector2(body_radius * 0.43, body_y - body_radius * 0.45), body_radius * 0.07, Color("#14212C"))
	elif kind.contains("cyborg") or kind.contains("sawyer"):
		draw_rect(Rect2(-body_radius * 0.8, body_y - body_radius * 0.7, body_radius * 1.6, body_radius * 1.55), col)
		draw_circle(Vector2(0, body_y - body_radius * 0.5), body_radius * 0.48, col.lightened(0.2))
		draw_circle(Vector2(-body_radius * 0.2, body_y - body_radius * 0.52), body_radius * 0.09, Color("#FF6E6E"))
		draw_circle(Vector2(body_radius * 0.22, body_y - body_radius * 0.52), body_radius * 0.09, Color("#8CCBFF"))
		draw_line(Vector2(body_radius * 0.7, body_y - body_radius * 0.2), Vector2(body_radius * 1.45, body_y - body_radius * 0.55), Color("#DCEAF5"), 4.0, true)
	elif kind.contains("lava") or kind.contains("magma") or kind == "volcano":
		_ellipse(Vector2(0, body_y + 3.0), body_radius * 0.9, body_radius * 0.9, col)
		draw_circle(Vector2(0, body_y - body_radius * 0.62), body_radius * 0.42, Color("#FFB35C"))
		draw_circle(Vector2(-body_radius * 0.2, body_y - body_radius * 0.68), body_radius * 0.08, Color("#3A1208"))
		draw_circle(Vector2(body_radius * 0.2, body_y - body_radius * 0.68), body_radius * 0.08, Color("#3A1208"))
		draw_line(Vector2(-body_radius * 0.45, body_y + body_radius * 0.3), Vector2(body_radius * 0.45, body_y + body_radius * 0.55), Color("#FFD36E"), 3.0, true)
	else:
		_ellipse(Vector2(0, body_y + 5.0), body_radius * 0.78, body_radius * 0.92, col)
		draw_circle(Vector2(0, body_y - body_radius * 0.65), body_radius * 0.48, Color("#F2C9A0"))
		draw_circle(Vector2(-body_radius * 0.17, body_y - body_radius * 0.7), body_radius * 0.07, Color("#17232E"))
		draw_circle(Vector2(body_radius * 0.17, body_y - body_radius * 0.7), body_radius * 0.07, Color("#17232E"))
		if is_boss:
			draw_colored_polygon(PackedVector2Array([Vector2(-body_radius * 0.52, body_y - body_radius * 1.0), Vector2(-body_radius * 0.28, body_y - body_radius * 1.38), Vector2(-body_radius * 0.05, body_y - body_radius * 1.02), Vector2(body_radius * 0.22, body_y - body_radius * 1.38), Vector2(body_radius * 0.52, body_y - body_radius * 1.0)]), Color("#F2C14E"))
		# Оружие
		var weapon_end: Vector2 = Vector2(body_radius * 1.28, body_y - body_radius * 0.25)
		draw_line(Vector2(body_radius * 0.55, body_y + body_radius * 0.1), weapon_end, Color("#E8F4FF"), 4.0 if is_boss else 3.0, true)
	# Телеграф удара
	if attack_windup > 0.0:
		var wind_col: Color = Color("#FF8F8F")
		wind_col.a = 0.8
		draw_arc(Vector2(0, 0), body_radius * 2.0, 0.0, TAU, 32, wind_col, 4.0, true)
	if stun_timer > 0.0:
		for k in range(3):
			var a2: float = bob_time * 5.0 + float(k) * 2.1
			draw_circle(Vector2(cos(a2) * 24.0, -body_radius * 1.55 + sin(a2) * 7.0), 4.0, Color("#FFE680"))
	# Полоска здоровья
	if hp < max_hp or is_boss:
		var w: float = 96.0 if is_boss else 58.0
		var y: float = -body_radius * (2.05 if is_boss else 1.8) - 12.0
		var bg: Color = pal["card"] as Color
		bg.a = 0.9
		draw_rect(Rect2(-w * 0.5, y, w, 8.0), bg)
		var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
		var fill_col: Color = Color("#D95757") if is_boss else Color("#4FAE78")
		draw_rect(Rect2(-w * 0.5 + 2.0, y + 2.0, (w - 4.0) * ratio, 4.0), fill_col)
	# Имя рядом с игроком или у босса
	if is_boss or (game != null and game.player != null and game.player.global_position.distance_to(global_position) < 310.0):
		var f: Font = ThemeDB.fallback_font
		var label: String = "%s Lv.%d" % [display_name, level]
		draw_string(f, Vector2(-120, -body_radius * 2.25 if is_boss else -body_radius * 1.95), label, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 12, pal["text"] as Color)
