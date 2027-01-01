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
var xp_reward: float = 0.0
var coin_reward: int = 0
var hp_show_timer: float = 0.0
var move_speed: float = 120.0
var damage: float = 12.0
var attack_range: float = 62.0
var aggro_radius: float = 230.0
var leash_radius: float = 520.0
var home_pos: Vector2 = Vector2.ZERO
var aggroed: bool = false
var returning: bool = false
var patrol_phase: float = 0.0
var lod_tier: int = 0
var lod_timer: float = 0.0
var slot_index: int = 0
var _redraw_accum: float = 0.0
var attack_timer: float = 0.0
var attack_windup: float = 0.0
var attack_cooldown: float = 1.35
var stun_timer: float = 0.0
var slow_timer: float = 0.0
var burn_timer: float = 0.0
var burn_dps: float = 0.0
var burn_tick: float = 0.0
var flash_timer: float = 0.0
var knockback_vel: Vector2 = Vector2.ZERO
var combo_window: float = 0.0
var combo_source_slot: String = ""
var combo_count: int = 0
var bob_time: float = 0.0
var facing: Vector2 = Vector2.RIGHT
var dead: bool = false
var body_radius: float = 27.0
var base_color: Color = Color("#8A5A44")
var _cat_sprite: Sprite2D = null
var _cat_mat: ShaderMaterial = null
var _cat_tex_size: float = 256.0
var _cat_flash_val: float = -1.0
var _cat_anim_time: float = 0.0
var _poly3: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _poly6: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _fill3(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	_poly3[0] = a
	_poly3[1] = b
	_poly3[2] = c
	draw_colored_polygon(_poly3, color)


func is_cat_kind() -> bool:
	return kind == "battle_cat" or kind == "cat_boss" or kind.contains("cat")


func setup(main_ref: SkySeaMain, data: Dictionary, island: Dictionary, spawn_pos: Vector2) -> void:
	game = main_ref
	kind = String(data.get("kind", "bandit"))
	display_name = String(data.get("name", "Враг"))
	level = clampi(int(data.get("level", 5)), 5, 675)
	is_boss = bool(data.get("boss", false)) or String(data.get("kind", "")).contains("_king") or String(data.get("kind", "")) in ["blade_captain", "cat_boss", "yeti", "sawyer", "vice_admiral", "greybeard", "warden", "chief_warden", "swan", "magma_admiral", "depth_lord", "thunderer", "cyborg"]
	island_id = String(island.get("id", ""))
	global_position = spawn_pos
	home_pos = spawn_pos
	slot_index = int(data.get("slot_index", 0))
	body_radius = 42.0 if is_boss else 26.0
	var lv_f: float = float(level)
	max_hp = float(int((45.0 + pow(lv_f, 1.55) * 9.5) * (4.5 if is_boss else 1.0)))
	hp = max_hp
	xp_reward = float(int(28.0 + pow(lv_f, 1.38) * 5.2))
	coin_reward = int(20.0 + lv_f * 11.0)
	move_speed = 96.0 + minf(lv_f * 0.22, 70.0) + (18.0 if is_boss else 0.0)
	damage = float(int((6.0 + pow(lv_f, 1.28) * 1.45) * (1.7 if is_boss else 1.0)))
	attack_range = 78.0 if is_boss else 58.0
	aggro_radius = 280.0 if is_boss else 230.0
	leash_radius = 520.0
	patrol_phase = float(abs(kind.hash()) % 628) * 0.01
	aggroed = false
	returning = false
	lod_tier = 0
	lod_timer = 0.0
	attack_cooldown = 1.75 if is_boss else 1.35
	base_color = _kind_color(kind)
	z_index = 2
	_setup_cat_sprite()
	_update_cat_art()
	queue_redraw()


func _setup_cat_sprite() -> void:
	if not is_cat_kind():
		return
	if not ResourceLoader.exists("res://assets/enemy_cat.png"):
		return
	var tex: Texture2D = load("res://assets/enemy_cat.png") as Texture2D
	if tex == null:
		return
	var tsize: Vector2 = tex.get_size()
	_cat_tex_size = maxf(1.0, maxf(tsize.x, tsize.y))
	var sh: Shader = Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float flash : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() {\n\tvec4 tex = texture(TEXTURE, UV);\n\tvec2 p = (UV - 0.5) * 2.0;\n\tfloat d = pow(abs(p.x), 4.0) + pow(abs(p.y), 4.0);\n\tfloat key = smoothstep(0.10, 0.30, tex.g - max(tex.r, tex.b));\n\tfloat edge = 1.0 - smoothstep(0.90, 1.0, d);\n\tfloat a = tex.a * (1.0 - key) * edge;\n\tvec3 col = tex.rgb;\n\tcol.g = min(col.g, max(col.r, col.b) * 1.04);\n\tcol = mix(col, vec3(1.0, 0.97, 0.88), flash * 0.85);\n\tfloat rim = smoothstep(0.80, 1.0, d);\n\tcol = mix(col, vec3(1.0, 0.93, 0.80), rim * 0.28 * (1.0 - flash));\n\tCOLOR = vec4(col, a);\n}\n"
	_cat_mat = ShaderMaterial.new()
	_cat_mat.shader = sh
	_cat_mat.set_shader_parameter("flash", 0.0)
	_cat_sprite = Sprite2D.new()
	_cat_sprite.texture = tex
	_cat_sprite.material = _cat_mat
	_cat_sprite.position = Vector2(0.0, -body_radius * 0.15)
	add_child(_cat_sprite)


func _update_cat_art() -> void:
	if _cat_sprite == null:
		return
	var wind_max: float = 0.46 if is_boss else 0.30
	var prog: float = 0.0
	if attack_windup > 0.0:
		prog = clampf(1.0 - attack_windup / wind_max, 0.0, 1.0)
	var jump_h: float = 14.0 if is_boss else 9.0
	var jump: float = sin(prog * PI) * jump_h
	var bob: float = sin(_cat_anim_time * (2.4 if is_boss else 3.1)) * (2.4 if is_boss else 1.5)
	var base_px: float = body_radius * (3.0 if is_boss else 2.7)
	var s: float = base_px / _cat_tex_size
	var stretch: float = 1.0 + 0.06 * sin(_cat_anim_time * 3.2) + 0.10 * sin(prog * PI)
	_cat_sprite.position = Vector2(-facing.x * 3.0, -body_radius * 0.15 + bob - jump)
	_cat_sprite.rotation = facing.x * 0.08 + facing.x * 0.26 * prog
	_cat_sprite.scale = Vector2(s * (1.0 - 0.07 * sin(prog * PI)), s * stretch)
	var fl: float = 0.0
	if flash_timer > 0.0:
		fl = clampf(flash_timer / 0.16, 0.0, 1.0)
	if _cat_mat != null and absf(fl - _cat_flash_val) > 0.01:
		_cat_flash_val = fl
		_cat_mat.set_shader_parameter("flash", fl)


func _kind_color(k: String) -> Color:
	if k == "cat_boss":
		return Color("#D98A4A")
	if k.contains("cat"):
		return Color("#E8B07A")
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


## Дистанционный LOD: 0 — обычный апдейт, 1 — упрощённый тик 4 Гц, 2 — спит.
func apply_lod(tier: int) -> void:
	if lod_tier != tier:
		lod_tier = tier
		lod_timer = 0.0
	if tier >= 2:
		if visible:
			visible = false
		if is_physics_processing():
			set_physics_process(false)
		if is_processing():
			set_process(false)
	else:
		if not visible:
			visible = true
		if not is_physics_processing():
			set_physics_process(true)
		if is_processing():
			set_process(false)


func _drop_aggro() -> void:
	aggroed = false
	returning = true
	attack_windup = 0.0
	velocity = Vector2.ZERO
	queue_redraw()


func _visual_tick(delta: float) -> void:
	if lod_tier >= 1:
		return
	_redraw_accum += delta
	if _redraw_accum >= 0.1:
		_redraw_accum = 0.0
		if visible:
			queue_redraw()


func _move_toward_point(target: Vector2, spd: float, delta: float) -> void:
	var to_t: Vector2 = target - global_position
	var d: float = to_t.length()
	if d < 0.5:
		velocity = Vector2.ZERO
		return
	var dir_v: Vector2 = to_t / d
	var step_len: float = minf(spd * delta, d)
	var next_pos: Vector2 = global_position + dir_v * step_len
	var in_safe_next: bool = game.is_peaceful_world(next_pos)
	if (game.is_on_land(next_pos) or not game.is_on_land(global_position)) and not in_safe_next:
		velocity = dir_v * spd
		global_position = next_pos
		return
	var step_x: Vector2 = global_position + Vector2(dir_v.x * step_len, 0.0)
	var step_y: Vector2 = global_position + Vector2(0.0, dir_v.y * step_len)
	if absf(dir_v.x) > 0.05 and game.is_on_land(step_x) and not game.is_peaceful_world(step_x):
		velocity = Vector2(dir_v.x * spd, 0.0)
		global_position = step_x
	elif absf(dir_v.y) > 0.05 and game.is_on_land(step_y) and not game.is_peaceful_world(step_y):
		velocity = Vector2(0.0, dir_v.y * spd)
		global_position = step_y
	else:
		velocity = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if lod_tier >= 2:
		return
	if lod_tier == 1:
		lod_timer += delta
		if lod_timer < 0.25:
			return
		delta = lod_timer
		lod_timer = 0.0
	bob_time += delta
	_cat_anim_time += delta
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - delta)
	if hp_show_timer > 0.0:
		hp_show_timer = maxf(0.0, hp_show_timer - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
	if burn_timer > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		burn_tick -= delta
		if burn_tick <= 0.0:
			burn_tick = 0.5
			if not dead and game != null and not game.is_modal_open():
				var bd: float = maxf(1.0, burn_dps * 0.5)
				take_damage(bd, "fire", Vector2.ZERO, 0.0, 0.0, "burn", false, true)
		if burn_timer <= 0.0:
			burn_dps = 0.0
	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
	if combo_window > 0.0:
		combo_window = maxf(0.0, combo_window - delta)
		if combo_window <= 0.0:
			combo_source_slot = ""
			combo_count = 0
	_update_cat_art()
	if dead or game == null:
		return
	if game.is_modal_open():
		return
	if not is_hostile():
		velocity = Vector2.ZERO
		return
	var pl: Player = game.player
	if pl == null:
		velocity = Vector2.ZERO
		return
	var player_pos: Vector2 = pl.global_position
	var to_player: Vector2 = player_pos - global_position
	var dist: float = to_player.length()
	if dist > 0.01:
		facing = to_player / dist
	var dist_home: float = global_position.distance_to(home_pos)
	var player_home_dist: float = player_pos.distance_to(home_pos)
	var player_safe: bool = game.is_peaceful_world(player_pos)
	if not player_safe and (pl.in_boat or pl.is_flying() or pl.dead):
		# Игрок в лодке/полёте/мёртв: активная погоня невозможна.
		if aggroed:
			_drop_aggro()
	# Точка агрессии: только сближение на aggro_radius или полученный урон.
	if aggroed:
		if player_safe or pl.in_boat or pl.is_flying() or pl.dead or dist_home > leash_radius or player_home_dist > leash_radius:
			_drop_aggro()
	elif not player_safe and not pl.in_boat and not pl.is_flying() and not pl.dead and dist <= aggro_radius:
		aggroed = true
		returning = false
		attack_windup = 0.0
	if knockback_vel.length() > 8.0:
		var next_kb: Vector2 = global_position + knockback_vel * delta
		if game.is_on_land(next_kb) or not game.is_on_land(global_position):
			global_position = next_kb
		knockback_vel = knockback_vel.move_toward(Vector2.ZERO, 720.0 * delta)
	if stun_timer > 0.0 and aggroed:
		velocity = Vector2.ZERO
		_visual_tick(delta)
		return
	if aggroed:
		if attack_windup > 0.0:
			attack_windup -= delta
			if attack_windup <= 0.0:
				_perform_attack()
		if pl.in_boat or pl.is_flying() or pl.dead:
			velocity = Vector2.ZERO
		elif dist > attack_range:
			var spd: float = move_speed * (0.55 if slow_timer > 0.0 else 1.0)
			_move_toward_point(player_pos, spd, delta)
		else:
			velocity = Vector2.ZERO
			if attack_timer <= 0.0 and attack_windup <= 0.0:
				attack_timer = attack_cooldown
				attack_windup = 0.46 if is_boss else 0.30
	elif returning or dist_home > 2.0:
		# Возврат на home_pos с восстановлением HP.
		returning = true
		attack_windup = 0.0
		hp = minf(max_hp, hp + max_hp * 0.85 * delta)
		if dist_home > 6.0:
			_move_toward_point(home_pos, move_speed * 1.3, delta)
		else:
			global_position = home_pos
			velocity = Vector2.ZERO
			returning = false
			hp = max_hp
			queue_redraw()
	else:
		# Спокойное дежурство/патруль в радиусе 38 px от home_pos.
		patrol_phase += delta * 0.55
		var patrol_target: Vector2 = home_pos + Vector2(cos(patrol_phase * 0.9), sin(patrol_phase * 1.3)) * 38.0
		if global_position.distance_to(patrol_target) > 10.0:
			_move_toward_point(patrol_target, move_speed * 0.28, delta)
		else:
			velocity = Vector2.ZERO
	_visual_tick(delta)


func is_hostile() -> bool:
	if game == null or game.player == null:
		return true
	return not WorldData.kind_aligned(kind, game.player.faction)


func _perform_attack() -> void:
	if game == null or dead:
		return
	if not is_hostile():
		return
	var pl: Player = game.player
	if pl == null or pl.in_boat:
		return
	var reach: float = 155.0 if is_boss else 76.0
	if pl.global_position.distance_to(global_position) <= reach:
		pl.take_damage(damage, global_position, false, true)
	if lod_tier >= 1:
		return
	if is_boss:
		game.fx.spawn_ring(global_position, base_color.lightened(0.35), 155.0, 0.38)
		game.fx.spawn_burst(global_position, base_color, 16, 260.0)
	else:
		game.fx.spawn_slash(global_position + facing * 30.0, facing.angle(), Color("#FFD0C0"), 66.0, 0.9, 0.2)


## Ассист при получении урона: максимум в радиусе 120 px, без цепной тревоги по острову.
func _alert_nearby(radius: float) -> void:
	if game == null or not is_hostile():
		return
	var pl: Player = game.player
	if pl != null and (pl.in_boat or pl.is_flying() or pl.dead or game.is_peaceful_world(pl.global_position)):
		return
	var r2: float = radius * radius
	for other_v in game.enemies:
		var other: Enemy = other_v as Enemy
		if other == null or other == self or not is_instance_valid(other) or other.dead:
			continue
		if other.lod_tier >= 2 or not other.is_hostile():
			continue
		if other.global_position.distance_squared_to(global_position) <= r2:
			other.aggroed = true
			other.returning = false
			other.attack_windup = 0.0


## Поджог: обновляет таймер и DPS, тикает раз в 0.5 с (максимум 8 тиков).
func apply_burn(duration: float, dps: float) -> void:
	if dead or duration <= 0.0 or dps <= 0.0:
		return
	burn_timer = maxf(burn_timer, minf(duration, 4.5))
	burn_dps = maxf(burn_dps, dps)
	if burn_tick <= 0.0:
		burn_tick = 0.5


func take_damage(amount: float, element: String = "physical", knockback: Vector2 = Vector2.ZERO, slow: float = 0.0, stun: float = 0.0, source_slot: String = "", opens_combo: bool = false, is_skill: bool = false) -> void:
	if dead:
		return
	var combo_hit: bool = combo_window > 0.0 and combo_source_slot != "" and source_slot != "" and source_slot != combo_source_slot
	var dmg: float = maxf(1.0, amount)
	if combo_hit:
		dmg *= 1.25
		combo_count += 1
		combo_window = 1.15
		combo_source_slot = source_slot
		stun = stun + 0.55
	elif opens_combo and source_slot != "":
		combo_window = 1.15
		combo_source_slot = source_slot
		combo_count = 0
	hp -= dmg
	flash_timer = 0.16
	hp_show_timer = 2.6
	if slow > 0.0:
		slow_timer = maxf(slow_timer, slow)
	if stun > 0.0:
		stun_timer = maxf(stun_timer, stun)
	if knockback.length() > 0.0:
		knockback_vel += knockback.limit_length(520.0)
	aggroed = true
	returning = false
	attack_windup = 0.0
	if game != null and game.player != null and source_slot != "burn":
		# Урон игрока заполняет Fury дракона (поджог не считается отдельным попаданием).
		game.player.on_damage_dealt(dmg, is_skill and String(element) != "fire")
	if game != null:
		if lod_tier == 0:
			var col: Color = _element_color(element)
			if combo_hit:
				col = Color("#FFE680")
			game.fx.spawn_damage(global_position + Vector2(0.0, -body_radius * 1.6), dmg, col, is_boss or dmg > 45.0 or combo_hit, element != "physical" or is_skill or combo_hit)
			if combo_hit:
				game.fx.spawn_combo_flash(global_position, Color("#FFE680"), body_radius * 2.4 + 34.0)
				game.fx.spawn_combo_text(global_position + Vector2(0.0, -body_radius * 2.5 - 14.0), combo_count)
				game.fx.spawn_burst(global_position, col, 5, 150.0)
			else:
				game.fx.spawn_burst(global_position, col, 7, 170.0)
		_alert_nearby(120.0)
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


## Овал одним полигоном из общей таблицы (без аллокаций и без 9 кругов).
func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	ChubrikVisuals._ellipse(self, center, rx, ry, color)


## Процедурный милый котик (калико): ушки, усы, лапки, хвост и царапающий удар.
func _draw_procedural_cat(body_y: float, flash_on: bool) -> void:
	var r: float = body_radius * (1.28 if is_boss else 1.0)
	var fur: Color = Color("#F6EAD8")
	var patch_orange: Color = Color("#E7A05A")
	var patch_dark: Color = Color("#4A3B33")
	var pink: Color = Color("#F2A8A0")
	if flash_on:
		fur = Color("#FFFFFF")
		patch_orange = Color("#FFE0B8")
		patch_dark = Color("#9A8A80")
	# Хвост пушистый, покачивается.
	var tail_a: float = sin(_cat_anim_time * 2.6) * 0.35
	var tail_base: Vector2 = Vector2(-r * 0.78, body_y + r * 0.45)
	var tail_mid: Vector2 = tail_base + Vector2(-r * 0.75, -r * 0.25 + tail_a * r * 0.4)
	var tail_tip: Vector2 = tail_mid + Vector2(-r * 0.35, -r * 0.72 - tail_a * r * 0.5)
	draw_line(tail_base, tail_mid, patch_orange, r * 0.30, false)
	draw_line(tail_mid, tail_tip, patch_orange, r * 0.24, false)
	draw_circle(tail_mid, r * 0.17, patch_orange)
	draw_circle(tail_tip, r * 0.14, patch_dark)
	# Лапки.
	draw_circle(Vector2(-r * 0.44, body_y + r * 0.86), r * 0.27, fur)
	draw_circle(Vector2(r * 0.44, body_y + r * 0.86), r * 0.27, fur)
	draw_circle(Vector2(-r * 0.44, body_y + r * 0.90), r * 0.10, pink)
	draw_circle(Vector2(r * 0.44, body_y + r * 0.90), r * 0.10, pink)
	# Тело-калико.
	_ellipse(Vector2(0.0, body_y + r * 0.36), r * 0.86, r * 0.80, fur)
	draw_circle(Vector2(-r * 0.42, body_y + r * 0.20), r * 0.36, patch_orange)
	draw_circle(Vector2(r * 0.46, body_y + r * 0.56), r * 0.30, patch_dark)
	# Голова.
	var head_y: float = body_y - r * 0.56
	# Ушки-треугольники (без аллокации массивов).
	_fill3(Vector2(-r * 0.62, head_y - r * 0.26), Vector2(-r * 0.50, head_y - r * 0.86), Vector2(-r * 0.12, head_y - r * 0.46), fur if not is_boss else patch_orange)
	_fill3(Vector2(r * 0.62, head_y - r * 0.26), Vector2(r * 0.50, head_y - r * 0.86), Vector2(r * 0.12, head_y - r * 0.46), patch_orange)
	_fill3(Vector2(-r * 0.54, head_y - r * 0.36), Vector2(-r * 0.49, head_y - r * 0.66), Vector2(-r * 0.28, head_y - r * 0.46), pink)
	_fill3(Vector2(r * 0.54, head_y - r * 0.36), Vector2(r * 0.49, head_y - r * 0.66), Vector2(r * 0.28, head_y - r * 0.46), pink)
	draw_circle(Vector2(0.0, head_y), r * 0.64, fur)
	draw_circle(Vector2(-r * 0.34, head_y - r * 0.26), r * 0.28, patch_dark)
	draw_circle(Vector2(r * 0.36, head_y - r * 0.06), r * 0.22, patch_orange)
	# Глазки, носик, рот, усы.
	var eye_y: float = head_y - r * 0.04
	var look_x: float = facing.x * r * 0.06
	draw_circle(Vector2(look_x - r * 0.23, eye_y), r * 0.095, Color("#1C2A36"))
	draw_circle(Vector2(look_x + r * 0.23, eye_y), r * 0.095, Color("#1C2A36"))
	draw_circle(Vector2(look_x - r * 0.20, eye_y - r * 0.035), r * 0.032, Color("#FFFFFF"))
	draw_circle(Vector2(look_x + r * 0.26, eye_y - r * 0.035), r * 0.032, Color("#FFFFFF"))
	draw_circle(Vector2(look_x, head_y + r * 0.13), r * 0.065, pink)
	draw_arc(Vector2(look_x, head_y + r * 0.17), r * 0.14, 0.25, PI - 0.25, 8, Color("#5A4032"), 1.8, false)
	var whisker: Color = Color("#8A7464")
	draw_line(Vector2(-r * 0.30, head_y + r * 0.16), Vector2(-r * 0.86, head_y + r * 0.10), whisker, 1.5, false)
	draw_line(Vector2(-r * 0.30, head_y + r * 0.24), Vector2(-r * 0.84, head_y + r * 0.34), whisker, 1.5, false)
	draw_line(Vector2(r * 0.30, head_y + r * 0.16), Vector2(r * 0.86, head_y + r * 0.10), whisker, 1.5, false)
	draw_line(Vector2(r * 0.30, head_y + r * 0.24), Vector2(r * 0.84, head_y + r * 0.34), whisker, 1.5, false)
	# Коронка/бандана главаря.
	if is_boss:
		var crown_y: float = head_y - r * 0.74
		draw_line(Vector2(-r * 0.40, crown_y + r * 0.24), Vector2(-r * 0.44, crown_y - r * 0.12), Color("#F2C14E"), r * 0.16, false)
		draw_line(Vector2(-r * 0.44, crown_y - r * 0.12), Vector2(-r * 0.20, crown_y + r * 0.06), Color("#F2C14E"), r * 0.16, false)
		draw_line(Vector2(-r * 0.20, crown_y + r * 0.06), Vector2(0.0, crown_y - r * 0.20), Color("#F2C14E"), r * 0.16, false)
		draw_line(Vector2(0.0, crown_y - r * 0.20), Vector2(r * 0.20, crown_y + r * 0.06), Color("#F2C14E"), r * 0.16, false)
		draw_line(Vector2(r * 0.20, crown_y + r * 0.06), Vector2(r * 0.44, crown_y - r * 0.12), Color("#F2C14E"), r * 0.16, false)
		draw_line(Vector2(r * 0.44, crown_y - r * 0.12), Vector2(r * 0.40, crown_y + r * 0.24), Color("#F2C14E"), r * 0.16, false)
		draw_circle(Vector2(0.0, crown_y + r * 0.05), r * 0.07, Color("#E8594F"))
	# Царапающий удар при замахе/атаке.
	if attack_windup > 0.0:
		var wind_max: float = 0.46 if is_boss else 0.30
		var prog: float = clampf(1.0 - attack_windup / wind_max, 0.0, 1.0)
		var claw_col: Color = Color("#FFE7D6")
		claw_col.a = 0.55 + 0.35 * sin(prog * PI)
		var claw_ang: float = facing.angle()
		for k in range(3):
			var off: float = (float(k) - 1.0) * 0.28
			var rr: float = r * (1.25 + 0.35 * sin(prog * PI))
			draw_arc(Vector2(0.0, body_y), rr, claw_ang - 0.75 + off, claw_ang + 0.25 + off, 12, claw_col, 4.0, false)


func _draw() -> void:
	var pal: Dictionary = WorldData.palette()
	var scale_factor: float = 1.42 if is_boss else 1.0
	var bob: float = sin(bob_time * (2.4 if is_boss else 3.1)) * (2.6 if is_boss else 1.6)
	var shadow_col: Color = pal["shadow"]
	_ellipse(Vector2(0, body_radius * 0.72), body_radius * (1.12 if is_cat_kind() else 1.0), body_radius * 0.42, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.65))
	var col: Color = base_color
	if flash_timer > 0.0:
		col = col.lightened(0.55)
	var body_y: float = -body_radius * 0.15 + bob
	# Силуэты по типу врага
	if is_cat_kind():
		if _cat_sprite == null:
			_draw_procedural_cat(body_y, flash_timer > 0.0)
	elif kind.contains("monkey") or kind.contains("gorilla"):
		_ellipse(Vector2(0, body_y + 4.0), body_radius * 0.92, body_radius * 0.95 * scale_factor, col)
		draw_circle(Vector2(-body_radius * 0.8, body_y - body_radius * 0.4), body_radius * 0.28, col.darkened(0.08))
		draw_circle(Vector2(body_radius * 0.8, body_y - body_radius * 0.4), body_radius * 0.28, col.darkened(0.08))
		draw_circle(Vector2(0, body_y - body_radius * 0.35), body_radius * 0.62, col.lightened(0.16))
		draw_circle(Vector2(-body_radius * 0.22, body_y - body_radius * 0.42), body_radius * 0.08, Color("#17232E"))
		draw_circle(Vector2(body_radius * 0.22, body_y - body_radius * 0.42), body_radius * 0.08, Color("#17232E"))
		draw_arc(Vector2(0, body_y - body_radius * 0.15), body_radius * 0.26, 0.15, PI - 0.15, 10, Color("#2E1A12"), 2.2, false)
	elif kind == "snowman":
		draw_circle(Vector2(0, body_y + body_radius * 0.55), body_radius * 0.85, col)
		draw_circle(Vector2(0, body_y - body_radius * 0.15), body_radius * 0.62, col.lightened(0.15))
		draw_circle(Vector2(-body_radius * 0.2, body_y - body_radius * 0.28), body_radius * 0.07, Color("#1A2632"))
		draw_circle(Vector2(body_radius * 0.2, body_y - body_radius * 0.28), body_radius * 0.07, Color("#1A2632"))
		_fill3(Vector2(0, body_y - body_radius * 0.16), Vector2(body_radius * 0.45, body_y - body_radius * 0.05), Vector2(0, body_y - body_radius * 0.03), Color("#F08A3C"))
	elif kind.contains("reef") or kind.contains("depth") or kind == "swan":
		_ellipse(Vector2(0, body_y + 2.0), body_radius * 0.95, body_radius * 0.72, col)
		_fill3(Vector2(-body_radius * 0.7, body_y), Vector2(-body_radius * 1.65, body_y - body_radius * 0.55), Vector2(-body_radius * 1.4, body_y + body_radius * 0.18), col.lightened(0.22))
		_fill3(Vector2(-body_radius * 0.7, body_y + 4.0), Vector2(-body_radius * 1.55, body_y + body_radius * 0.65), Vector2(-body_radius * 1.2, body_y + body_radius * 0.18), col.darkened(0.12))
		draw_circle(Vector2(body_radius * 0.35, body_y - body_radius * 0.42), body_radius * 0.22, Color("#F4FBFF"))
		draw_circle(Vector2(body_radius * 0.43, body_y - body_radius * 0.45), body_radius * 0.07, Color("#14212C"))
	elif kind.contains("cyborg") or kind.contains("sawyer"):
		draw_rect(Rect2(-body_radius * 0.8, body_y - body_radius * 0.7, body_radius * 1.6, body_radius * 1.55), col)
		draw_circle(Vector2(0, body_y - body_radius * 0.5), body_radius * 0.48, col.lightened(0.2))
		draw_circle(Vector2(-body_radius * 0.2, body_y - body_radius * 0.52), body_radius * 0.09, Color("#FF6E6E"))
		draw_circle(Vector2(body_radius * 0.22, body_y - body_radius * 0.52), body_radius * 0.09, Color("#8CCBFF"))
		draw_line(Vector2(body_radius * 0.7, body_y - body_radius * 0.2), Vector2(body_radius * 1.45, body_y - body_radius * 0.55), Color("#DCEAF5"), 4.0, false)
	elif kind.contains("lava") or kind.contains("magma") or kind == "volcano":
		_ellipse(Vector2(0, body_y + 3.0), body_radius * 0.9, body_radius * 0.9, col)
		draw_circle(Vector2(0, body_y - body_radius * 0.62), body_radius * 0.42, Color("#FFB35C"))
		draw_circle(Vector2(-body_radius * 0.2, body_y - body_radius * 0.68), body_radius * 0.08, Color("#3A1208"))
		draw_circle(Vector2(body_radius * 0.2, body_y - body_radius * 0.68), body_radius * 0.08, Color("#3A1208"))
		draw_line(Vector2(-body_radius * 0.45, body_y + body_radius * 0.3), Vector2(body_radius * 0.45, body_y + body_radius * 0.55), Color("#FFD36E"), 3.0, false)
	else:
		_ellipse(Vector2(0, body_y + 5.0), body_radius * 0.78, body_radius * 0.92, col)
		draw_circle(Vector2(0, body_y - body_radius * 0.65), body_radius * 0.48, Color("#F2C9A0"))
		draw_circle(Vector2(-body_radius * 0.17, body_y - body_radius * 0.7), body_radius * 0.07, Color("#17232E"))
		draw_circle(Vector2(body_radius * 0.17, body_y - body_radius * 0.7), body_radius * 0.07, Color("#17232E"))
		if is_boss:
			draw_line(Vector2(-body_radius * 0.52, body_y - body_radius * 1.0), Vector2(-body_radius * 0.28, body_y - body_radius * 1.38), Color("#F2C14E"), 4.0, false)
			draw_line(Vector2(-body_radius * 0.28, body_y - body_radius * 1.38), Vector2(-body_radius * 0.05, body_y - body_radius * 1.02), Color("#F2C14E"), 4.0, false)
			draw_line(Vector2(-body_radius * 0.05, body_y - body_radius * 1.02), Vector2(body_radius * 0.22, body_y - body_radius * 1.38), Color("#F2C14E"), 4.0, false)
			draw_line(Vector2(body_radius * 0.22, body_y - body_radius * 1.38), Vector2(body_radius * 0.52, body_y - body_radius * 1.0), Color("#F2C14E"), 4.0, false)
		# Оружие
		var weapon_end: Vector2 = Vector2(body_radius * 1.28, body_y - body_radius * 0.25)
		draw_line(Vector2(body_radius * 0.55, body_y + body_radius * 0.1), weapon_end, Color("#E8F4FF"), 4.0 if is_boss else 3.0, false)
	# Телеграф удара
	if attack_windup > 0.0:
		var wind_col: Color = Color("#FF8F8F")
		wind_col.a = 0.8
		draw_arc(Vector2(0, 0), body_radius * 2.0, 0.0, TAU, 18, wind_col, 4.0, false)
	if stun_timer > 0.0:
		for k in range(3):
			var a2: float = bob_time * 5.0 + float(k) * 2.1
			draw_circle(Vector2(cos(a2) * 24.0, -body_radius * 1.55 + sin(a2) * 7.0), 4.0, Color("#FFE680"))
	# Компактная полоска здоровья (всегда над врагом)
	var w: float = 104.0 if is_boss else 62.0
	var bar_y: float = -body_radius * (2.05 if is_boss else 1.8) - 12.0
	var bg: Color = pal["card"] as Color
	bg.a = 0.92
	draw_rect(Rect2(-w * 0.5 - 1.0, bar_y - 1.0, w + 2.0, 10.0), bg)
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	var fill_col: Color = Color("#D95757") if is_boss else Color("#4FAE78")
	draw_rect(Rect2(-w * 0.5 + 1.5, bar_y + 1.5, (w - 3.0) * ratio, 5.0), fill_col)
	# Плашка уровня: красная, если враг на 5+ уровней выше игрока
	var over_level: bool = game != null and game.player != null and level >= game.player.level + 5
	var plate_bg: Color = Color("#C62828") if over_level else (pal["active"] as Color)
	var plate_fg: Color = Color("#FFFFFF") if over_level else (pal["on_active"] as Color)
	var plate_rect: Rect2 = Rect2(-19.0, bar_y - 19.0, 38.0, 15.0)
	draw_rect(plate_rect, plate_bg)
	var f: Font = ThemeDB.fallback_font
	var lv_txt: String = "Lv.%d" % level
	draw_string(f, Vector2(plate_rect.position.x, plate_rect.position.y + 11.5), lv_txt, HORIZONTAL_ALIGNMENT_CENTER, plate_rect.size.x, 10, plate_fg)
	# Число HP показывается после получения урона
	if hp_show_timer > 0.0:
		var hp_txt: String = format_hp(maxf(0.0, hp))
		draw_string_outline(f, Vector2(-w * 0.5, bar_y + 21.0), hp_txt, HORIZONTAL_ALIGNMENT_CENTER, w, 10, 3, Color(0.0, 0.0, 0.0, 0.55))
		draw_string(f, Vector2(-w * 0.5, bar_y + 21.0), hp_txt, HORIZONTAL_ALIGNMENT_CENTER, w, 10, pal["text"] as Color)
	# Имя рядом с игроком или у босса
	if is_boss or (game != null and game.player != null and game.player.global_position.distance_to(global_position) < 310.0):
		draw_string_outline(f, Vector2(-120, bar_y - 25.0), display_name, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 12, 3, Color(0.0, 0.0, 0.0, 0.5))
		draw_string(f, Vector2(-120, bar_y - 25.0), display_name, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 12, pal["text"] as Color)


static func format_hp(v: float) -> String:
	if v >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if v >= 100000.0:
		return "%dk" % int(round(v / 1000.0))
	if v >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return str(int(round(v)))
