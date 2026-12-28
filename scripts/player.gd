class_name Player
extends CharacterBody2D

## Игрок: передвижение, 3-ударное комбо, рывок, прыжки, техники, плоды и сохранение.

var game: SkySeaMain
var max_hp: float = 120.0
var hp: float = 120.0
var level: int = 1
var xp: float = 0.0
var coins: int = 0
var faction: String = ""
var stat_points: int = 0
var stats: Dictionary = {"melee": 1, "defense": 1, "sword": 1, "fruit": 1}
var current_fruit: String = ""
var fruit_mastery: Dictionary = {}
var sword_mastery: float = 0.0
var fruit_inventory: Array[String] = []
var owned_boats: Array[String] = ["sloop"]
var active_boat_type: String = "sloop"
var home_point: Vector2 = Vector2.ZERO
var home_island_id: String = ""
var techniques: Dictionary = {"air_jump": false, "aura": false, "instinct": false}
var aura_active: bool = false
var instinct_active: bool = false
var weapon_level: int = 0
var gacha_ready_at: float = 0.0
var active_quest: String = ""
var selected_hero: String = "izumi"
var in_boat: bool = false
var active_boat: Boat = null
var dead: bool = false
var facing: Vector2 = Vector2.RIGHT
var attack_timer: float = 0.0
var attack_anim: float = 0.0
var attack_lock: float = 0.0
var combo_index: int = 0
var combo_window: float = 0.0
var dash_timer: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var invuln_timer: float = 0.0
var dodge_charges: int = 1
var dodge_recharge_timer: float = 0.0
var jump_height: float = 0.0
var jump_vel: float = 0.0
var air_jumps_left: int = 0
var flight_timer: float = 0.0
var skill_cd: Array[float] = [0.0, 0.0, 0.0]
var skill_max_cd: Array[float] = [1.0, 1.0, 1.0]
var water_tick: float = 0.0
var water_knockback: float = 0.0
var ice_trail_timer: float = 0.0
var bob_time: float = 0.0
var hit_flash: float = 0.0
var regen_timer: float = 4.0
var _redraw_accum: float = 0.0
var _aura_trail_timer: float = 0.0
var _hero_portrait: Texture2D = null
var _hero_portrait_key: String = ""
const HP_REGEN_DELAY := 4.0
const HP_REGEN_RATE := 0.02


static func normalize_hero(hero_id: String) -> String:
	if hero_id == "akari":
		return "akari"
	return "izumi"


static func hero_display_name(hero_id: String) -> String:
	if normalize_hero(hero_id) == "akari":
		return "Акари"
	return "Идзуми"


func hero_accent_color() -> Color:
	if selected_hero == "akari":
		return Color("#FF7B6B")
	return Color("#3FB4F0")


func hero_trail_color() -> Color:
	if selected_hero == "akari":
		return Color("#FF9A86")
	return Color("#8FD8FF")


func _refresh_hero_portrait() -> void:
	var key: String = normalize_hero(selected_hero)
	_hero_portrait_key = key
	_hero_portrait = null
	var path: String = "res://assets/hero_%s.png" % key
	if ResourceLoader.exists(path):
		_hero_portrait = load(path) as Texture2D


func set_selected_hero(hero_id: String) -> void:
	selected_hero = normalize_hero(hero_id)
	faction = "Дозорный" if selected_hero == "akari" else "Пират"
	_refresh_hero_portrait()
	queue_redraw()


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	z_index = 5
	recalc_stats()
	dodge_charges = dodge_max_charges()
	_refresh_hero_portrait()


func xp_to_next() -> float:
	return 90.0 + float(level) * 55.0


func recalc_stats() -> void:
	var old_max: float = max_hp
	max_hp = 100.0 + float(level - 1) * 18.0 + float(int(stats.get("defense", 1))) * 25.0
	if old_max <= 1.0:
		hp = max_hp
	else:
		hp = minf(max_hp, hp + maxf(0.0, max_hp - old_max))


func has_fruit() -> bool:
	return current_fruit != ""


func is_flying() -> bool:
	return flight_timer > 0.0


func dodge_max_charges() -> int:
	if bool(techniques.get("instinct", false)):
		return 3 if instinct_active else 2
	return 1


func max_air_jumps() -> int:
	if bool(techniques.get("air_jump", false)):
		return 3 if aura_active else 2
	return 0


func get_fruit_mastery(fruit_id: String) -> float:
	if fruit_id == "":
		return 0.0
	return float(fruit_mastery.get(fruit_id, 0.0))


func add_fruit_mastery(fruit_id: String, amount: float) -> void:
	if fruit_id == "":
		return
	fruit_mastery[fruit_id] = get_fruit_mastery(fruit_id) + amount


func set_current_fruit(fruit_id: String) -> void:
	current_fruit = fruit_id
	if fruit_id != "" and not fruit_mastery.has(fruit_id):
		fruit_mastery[fruit_id] = 0.0
	for i in range(3):
		skill_cd[i] = 0.0
		skill_max_cd[i] = 1.0


func set_home_point(island_id: String, pos: Vector2) -> void:
	home_island_id = island_id
	home_point = pos


func get_skill_cooldown(slot: int) -> float:
	if slot < 0 or slot >= skill_cd.size():
		return 0.0
	return skill_cd[slot]


func _unhandled_input(event: InputEvent) -> void:
	if game == null or game.is_modal_open():
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_Q:
					try_dash()
				KEY_SPACE:
					try_jump()
				KEY_Z:
					use_skill(0)
				KEY_X:
					use_skill(1)
				KEY_C:
					use_skill(2)
				KEY_E, KEY_F:
					game.try_interact()
				KEY_J, KEY_K:
					attack()


func _read_move_input() -> Vector2:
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
	if hit_flash > 0.0:
		hit_flash -= delta
	if attack_anim > 0.0:
		attack_anim -= delta
	if attack_lock > 0.0:
		attack_lock -= delta
	if attack_timer > 0.0:
		attack_timer -= delta
	if combo_window > 0.0:
		combo_window -= delta
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if dash_timer > 0.0:
		dash_timer -= delta
	if flight_timer > 0.0:
		flight_timer -= delta
	for i in range(3):
		if skill_cd[i] > 0.0:
			skill_cd[i] = maxf(0.0, skill_cd[i] - delta)
	if dodge_charges < dodge_max_charges():
		dodge_recharge_timer -= delta
		if dodge_recharge_timer <= 0.0:
			dodge_charges += 1
			dodge_recharge_timer = 1.9 if instinct_active else 2.8
	else:
		dodge_recharge_timer = 1.9 if instinct_active else 2.8
	if dead:
		regen_timer = 0.0
	elif hp > 0.0 and hp < max_hp:
		regen_timer += delta
		if regen_timer >= HP_REGEN_DELAY:
			hp = minf(max_hp, hp + max_hp * HP_REGEN_RATE * delta)
	else:
		regen_timer = HP_REGEN_DELAY
	if game == null:
		return
	if aura_active and bool(techniques.get("aura", false)) and not in_boat and not dead and game.game_started:
		_aura_trail_timer -= delta
		if _aura_trail_timer <= 0.0:
			_aura_trail_timer = 0.075
			if game.fx != null:
				game.fx.spawn_obsidian_trail(global_position + Vector2(0.0, 8.0), Color("#221733"), 13.0, 0.36)
	if in_boat:
		if active_boat != null and is_instance_valid(active_boat):
			global_position = active_boat.global_position
		velocity = Vector2.ZERO
		return
	if game.is_modal_open() or not game.game_started or dead:
		velocity = Vector2.ZERO
		_tick_visual(delta, false)
		return
	var input_dir: Vector2 = _read_move_input()
	if dash_timer > 0.0:
		input_dir = dash_dir
	elif input_dir.length() > 0.08:
		facing = input_dir.normalized()
	var speed: float = 260.0
	if dash_timer > 0.0:
		speed = 760.0
	elif flight_timer > 0.0:
		speed = 535.0
	if attack_lock > 0.0 and dash_timer <= 0.0:
		speed *= 0.35
	velocity = input_dir * speed
	if velocity.length() > 0.1:
		_try_move(delta)
	else:
		velocity = Vector2.ZERO
	if water_knockback > 0.0:
		water_knockback -= delta
		var safe: Vector2 = game.nearest_safe_point(global_position)
		global_position = global_position.move_toward(safe, 690.0 * delta)
		if global_position.distance_to(safe) < 10.0:
			global_position = safe
			water_knockback = 0.0
	_handle_water(delta)
	if jump_height > 0.0 or jump_vel > 0.0:
		jump_height += jump_vel * delta
		jump_vel -= 760.0 * delta
		if jump_height <= 0.0:
			jump_height = 0.0
			jump_vel = 0.0
			air_jumps_left = max_air_jumps()
	var active_fx: bool = velocity.length() > 0.1 or attack_anim > 0.0 or hit_flash > 0.0 or dash_timer > 0.0 or flight_timer > 0.0 or jump_height > 0.0 or combo_window > 0.0
	_tick_visual(delta, active_fx)


## Перерисовка игрока только при смене состояния/анимации, в покое — 10 Гц.
func _tick_visual(delta: float, force: bool = false) -> void:
	if force:
		_redraw_accum = 0.0
		queue_redraw()
		return
	_redraw_accum += delta
	if _redraw_accum >= 0.1:
		_redraw_accum = 0.0
		queue_redraw()


func _try_move(delta: float) -> void:
	var next_pos: Vector2 = global_position + velocity * delta
	if game.can_player_enter(next_pos):
		move_and_slide()
		return
	var vx: Vector2 = Vector2(velocity.x, 0.0)
	if absf(vx.x) > 0.1 and game.can_player_enter(global_position + vx * delta):
		velocity = vx
		move_and_slide()
		return
	var vy: Vector2 = Vector2(0.0, velocity.y)
	if absf(vy.y) > 0.1 and game.can_player_enter(global_position + vy * delta):
		velocity = vy
		move_and_slide()
		return
	velocity = Vector2.ZERO


func _handle_water(delta: float) -> void:
	if game.is_on_land(global_position):
		water_tick = 0.0
		return
	if flight_timer > 0.0:
		return
	if current_fruit == "ice":
		ice_trail_timer -= delta
		if ice_trail_timer <= 0.0:
			ice_trail_timer = 0.10
			game.add_frozen_patch(global_position)
			game.fx.spawn_burst(global_position, Color("#CFF5FF"), 3, 55.0, 3.0)
		return
	if current_fruit != "":
		if water_knockback <= 0.0:
			water_tick -= delta
			if water_tick <= 0.0:
				water_tick = 0.75
				water_knockback = 0.55
				var dmg: float = 10.0 + float(level) * 0.28
				game.fx.spawn_ring(global_position, Color("#8CCBFF"), 92.0, 0.45)
				game.fx.spawn_burst(global_position, Color("#CBE6FF"), 12, 190.0)
				take_damage(dmg, global_position + Vector2(0.0, 40.0), true)
	else:
		# Без плода вода непроходима: мягко возвращаем на берег.
		var safe2: Vector2 = game.nearest_safe_point(global_position)
		global_position = global_position.move_toward(safe2, 480.0 * delta)


func try_dash() -> void:
	if in_boat or game == null or game.is_modal_open() or not game.game_started or dead:
		return
	dodge_charges = min(dodge_charges, dodge_max_charges())
	if dodge_charges <= 0:
		game.hud.toast("Рывок перезаряжается")
		return
	var dir: Vector2 = _read_move_input()
	if dir.length() < 0.1:
		dir = facing
	dash_dir = dir.normalized()
	facing = dash_dir
	dodge_charges -= 1
	if dodge_recharge_timer <= 0.0:
		dodge_recharge_timer = 1.9 if instinct_active else 2.8
	dash_timer = 0.19
	invuln_timer = maxf(invuln_timer, 0.42 if instinct_active else 0.32)
	var hcol: Color = hero_accent_color()
	var tcol: Color = hero_trail_color()
	game.fx.spawn_burst(global_position, hcol, 10, 180.0)
	game.fx.spawn_ring(global_position, hcol, 60.0, 0.22)
	game.fx.spawn_afterimage_pair(global_position, dash_dir, tcol, 34.0)
	if instinct_active or bool(techniques.get("instinct", false)):
		game.fx.spawn_instinct_ring(global_position, hcol.lightened(0.18), 84.0 if instinct_active else 66.0, 0.36)


func try_jump() -> void:
	if in_boat or game == null or game.is_modal_open() or not game.game_started or dead:
		return
	if jump_height <= 0.0:
		jump_vel = 255.0
		jump_height = 0.5
		air_jumps_left = max_air_jumps()
		game.fx.spawn_ring(global_position, Color("#CBE6FF"), 38.0, 0.2)
	elif air_jumps_left > 0:
		air_jumps_left -= 1
		jump_vel = 235.0
		jump_height = maxf(jump_height, 2.0)
		var tcol: Color = hero_trail_color()
		var hcol: Color = hero_accent_color()
		game.fx.spawn_ring(global_position, hcol, 56.0, 0.25)
		game.fx.spawn_burst(global_position, hcol.lightened(0.25), 8, 140.0)
		game.fx.spawn_afterimage_pair(global_position + Vector2(0.0, 6.0), facing, tcol, 18.0)
	elif bool(techniques.get("air_jump", false)):
		game.hud.toast("Воздушные прыжки перезаряжаются")
	else:
		game.hud.toast("Изучите Воздушный прыжок на Зимнем острове")


func attack() -> void:
	if in_boat or game == null or game.is_modal_open() or not game.game_started or dead or attack_lock > 0.08:
		return
	if combo_window > 0.0:
		combo_index = (combo_index + 1) % 3
	else:
		combo_index = 0
	combo_window = 0.72
	attack_lock = 0.25 if combo_index < 2 else 0.34
	attack_anim = 0.27 if combo_index < 2 else 0.36
	attack_timer = attack_lock
	var mults: Array[float] = [1.0, 1.16, 1.68]
	var ranges: Array[float] = [98.0, 108.0, 134.0]
	var dmg: float = 16.0 + float(level) * 1.55 + float(int(stats.get("melee", 1))) * 3.1 + float(int(stats.get("sword", 1))) * 2.4 + sword_mastery * 0.13 + float(weapon_level) * 5.0
	dmg *= mults[combo_index]
	if aura_active:
		dmg *= 1.38
	var atk_range: float = ranges[combo_index]
	var hit_any: bool = false
	var enemies_copy: Array[Enemy] = game.enemies.duplicate()
	for enemy in enemies_copy:
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		var to_e: Vector2 = enemy.global_position - global_position
		var dist: float = to_e.length()
		if dist <= atk_range + enemy.body_radius:
			if dist < 48.0 or facing.dot(to_e.normalized()) > 0.22:
				var kb: Vector2 = to_e.normalized() * (150.0 if combo_index == 2 else 72.0)
				enemy.take_damage(dmg, "physical", kb, 0.0, 0.18 if combo_index == 2 else 0.0)
				hit_any = true
				sword_mastery += 0.55
	if hit_any:
		game.fx.spawn_burst(global_position + facing * 46.0, Color("#D2E9FF"), 5, 150.0)
	var slash_col: Color = Color("#E6F1FC")
	if aura_active:
		slash_col = Color("#B08CFF")
	if combo_index == 2:
		# Третий удар комбо: широкая серповидная дуга, ударная волна и тряска камеры.
		game.fx.spawn_slash(global_position + facing * 22.0, facing.angle(), slash_col, atk_range * 1.18, 2.35, 0.34)
		game.fx.spawn_slash(global_position + facing * 14.0, facing.angle() - 0.35, slash_col.lightened(0.35), atk_range * 0.86, 1.55, 0.28)
		game.fx.spawn_shockwave(global_position, slash_col.lightened(0.12), atk_range * 1.16, 0.42)
		game.fx.spawn_ring(global_position, slash_col, atk_range * 0.78, 0.28)
		game.shake_camera(0.08, 8.5)
	else:
		game.fx.spawn_slash(global_position + facing * 24.0, facing.angle(), slash_col, atk_range, 1.25, 0.23)


func use_skill(slot: int) -> void:
	if in_boat or game == null or game.is_modal_open() or not game.game_started or dead:
		return
	if slot < 0 or slot > 2:
		return
	if current_fruit == "":
		game.hud.toast("Нет физического плода")
		return
	var mastery: float = get_fruit_mastery(current_fruit)
	var threshold: float = FruitData.mastery_threshold(slot)
	if mastery < threshold:
		game.hud.toast("Навык откроется на мастерстве %.0f (сейчас %.0f)" % [threshold, mastery])
		return
	if skill_cd[slot] > 0.0:
		game.hud.toast("Навык перезаряжается: %.1f с" % skill_cd[slot])
		return
	var fdata: Dictionary = FruitData.fruit(current_fruit)
	if fdata.is_empty():
		return
	var skills: Array = fdata["skills"] as Array
	if slot >= skills.size():
		return
	var sk: Dictionary = skills[slot] as Dictionary
	var cd: float = float(sk.get("cooldown", 3.0))
	skill_cd[slot] = cd
	skill_max_cd[slot] = cd
	var dir: Vector2 = _read_move_input()
	if dir.length() > 0.12:
		facing = dir.normalized()
	var before_mastery: float = mastery
	add_fruit_mastery(current_fruit, 1.5)
	game.cast_fruit_skill(current_fruit, slot, global_position, facing, self)
	for check_slot in range(3):
		var th: float = FruitData.mastery_threshold(check_slot)
		if before_mastery < th and get_fruit_mastery(current_fruit) >= th:
			var unlocked_name: String = String(((skills[check_slot] as Dictionary).get("name", "Навык")))
			game.hud.toast("Открыт навык: %s" % unlocked_name)
	game.save_game()


func start_flight(duration: float) -> void:
	flight_timer = maxf(flight_timer, duration)
	if game != null:
		game.hud.toast("Полёт света!")
		game.fx.spawn_ring(global_position, Color("#FFE680"), 110.0, 0.4)
		game.fx.spawn_burst(global_position, Color("#FFE680"), 14, 220.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, ignore_invuln: bool = false) -> void:
	if dead or game == null:
		return
	if in_boat and not ignore_invuln:
		return
	if not ignore_invuln:
		if invuln_timer > 0.0:
			return
		if instinct_active and bool(techniques.get("instinct", false)) and randf() < 0.16:
			game.hud.toast("Инстинкт: уклонение")
			game.fx.spawn_burst(global_position, Color("#B8E2FF"), 8, 160.0)
			return
	var reduction: float = 1.0 - minf(0.55, float(int(stats.get("defense", 1))) * 0.018)
	var dmg: float = maxf(1.0, amount * reduction)
	hp -= dmg
	hit_flash = 0.18
	regen_timer = 0.0
	if not ignore_invuln:
		invuln_timer = 0.26
	game.fx.spawn_damage(global_position + Vector2(0.0, -38.0), dmg, Color("#FF7B7B"), false)
	if source_pos != Vector2.ZERO:
		var push: Vector2 = global_position - source_pos
		if push.length() > 0.1 and not ignore_invuln:
			global_position += push.normalized() * 12.0
	if hp <= 0.0:
		_die()
	elif game.hud != null:
		game.hud.queue_redraw()


func _die() -> void:
	if dead:
		return
	dead = true
	if game == null:
		return
	var respawn: Vector2 = home_point
	if home_island_id == "":
		var start_island: Dictionary = WorldData.island_by_id("start")
		if not start_island.is_empty():
			var sd: Vector2 = WorldData.dock_direction(start_island)
			var sr: float = float(start_island.get("radius", 1800.0))
			respawn = (start_island.get("pos", Vector2(-10400.0, 5600.0)) as Vector2) + sd * (sr * 0.62)
		else:
			respawn = Vector2(-10400.0, 5600.0)
	global_position = respawn
	hp = max_hp
	invuln_timer = 2.2
	dead = false
	water_knockback = 0.0
	game.fx.spawn_ring(global_position, Color("#8CCBFF"), 130.0, 0.55)
	game.hud.toast("Вы возвращены к точке возрождения")
	game.save_game()


func heal_full() -> void:
	hp = max_hp
	if game != null:
		game.fx.spawn_ring(global_position, Color("#7DE2A8"), 95.0, 0.45)


func gain_xp(amount: float) -> void:
	xp += maxf(0.0, amount)
	var leveled: bool = false
	while xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		stat_points += 3
		leveled = true
		recalc_stats()
		hp = max_hp
	if leveled and game != null:
		game.fx.spawn_ring(global_position, Color("#FFE680"), 140.0, 0.6)
		game.fx.spawn_burst(global_position, Color("#FFE680"), 22, 240.0)
		game.hud.toast("Новый уровень: %d! +3 очка характеристик" % level)


func add_coins(amount: int) -> void:
	coins = maxi(0, coins + amount)


func spend_stat(stat_name: String) -> bool:
	if stat_points <= 0:
		return false
	if not stats.has(stat_name):
		return false
	if stat_name not in ["melee", "defense", "sword", "fruit"]:
		return false
	stats[stat_name] = int(stats.get(stat_name, 1)) + 1
	stat_points -= 1
	recalc_stats()
	hp = minf(max_hp, hp + 18.0)
	if game != null:
		game.save_game()
	return true


func board_boat(boat: Boat) -> void:
	if in_boat or boat == null:
		return
	in_boat = true
	active_boat = boat
	boat.boarded = true
	global_position = boat.global_position
	velocity = Vector2.ZERO
	queue_redraw()
	hp = minf(max_hp, hp + 8.0)
	if game != null:
		game.hud.toast("Посадка: %s" % boat.display_name)


func leave_boat(drop_pos: Vector2) -> void:
	if not in_boat:
		return
	var old_boat: Boat = active_boat
	if old_boat != null and is_instance_valid(old_boat):
		old_boat.boarded = false
		old_boat.velocity = Vector2.ZERO
	in_boat = false
	active_boat = null
	global_position = drop_pos
	velocity = Vector2.ZERO
	queue_redraw()
	invuln_timer = maxf(invuln_timer, 0.5)
	if game != null:
		game.hud.toast("Высадка на берег")
		game.save_game()


func to_save_dict() -> Dictionary:
	return {
		"version": 1,
		"level": level,
		"xp": xp,
		"coins": coins,
		"faction": faction,
		"stats": stats.duplicate(true),
		"stat_points": stat_points,
		"current_fruit": current_fruit,
		"fruit_mastery": fruit_mastery.duplicate(true),
		"sword_mastery": sword_mastery,
		"fruit_storage": Array(fruit_inventory),
		"owned_boats": Array(owned_boats),
		"active_boat_type": active_boat_type,
		"home_point": [home_point.x, home_point.y],
		"home_island_id": home_island_id,
		"techniques": techniques.duplicate(true),
		"aura_active": aura_active,
		"instinct_active": instinct_active,
		"weapon_level": weapon_level,
		"gacha_ready_at": gacha_ready_at,
		"active_quest": active_quest,
		"selected_hero": selected_hero,
		"hp": hp
	}


func apply_save_dict(data: Dictionary) -> void:
	level = maxi(1, int(data.get("level", 1)))
	xp = maxf(0.0, float(data.get("xp", 0.0)))
	coins = maxi(0, int(data.get("coins", 0)))
	faction = String(data.get("faction", ""))
	stat_points = maxi(0, int(data.get("stat_points", 0)))
	var saved_stats: Dictionary = data.get("stats", {}) as Dictionary
	for key in ["melee", "defense", "sword", "fruit"]:
		stats[key] = maxi(1, int(saved_stats.get(key, 1)))
	current_fruit = String(data.get("current_fruit", ""))
	fruit_mastery = {}
	var saved_mastery: Dictionary = data.get("fruit_mastery", {}) as Dictionary
	for key in saved_mastery.keys():
		fruit_mastery[String(key)] = maxf(0.0, float(saved_mastery[key]))
	sword_mastery = maxf(0.0, float(data.get("sword_mastery", 0.0)))
	fruit_inventory = []
	var saved_storage: Array = data.get("fruit_storage", []) as Array
	for item in saved_storage:
		fruit_inventory.append(String(item))
	owned_boats = []
	var saved_boats: Array = data.get("owned_boats", ["sloop"]) as Array
	for item in saved_boats:
		owned_boats.append(String(item))
	if not owned_boats.has("sloop"):
		owned_boats.append("sloop")
	active_boat_type = String(data.get("active_boat_type", "sloop"))
	if not owned_boats.has(active_boat_type):
		active_boat_type = "sloop"
	var hp_arr: Array = data.get("home_point", [0.0, 0.0]) as Array
	if hp_arr.size() >= 2:
		home_point = Vector2(float(hp_arr[0]), float(hp_arr[1]))
	home_island_id = String(data.get("home_island_id", ""))
	var saved_tech: Dictionary = data.get("techniques", {}) as Dictionary
	for tech in ["air_jump", "aura", "instinct"]:
		techniques[tech] = bool(saved_tech.get(tech, false))
	aura_active = bool(data.get("aura_active", false))
	instinct_active = bool(data.get("instinct_active", false))
	weapon_level = maxi(0, int(data.get("weapon_level", 0)))
	gacha_ready_at = maxf(0.0, float(data.get("gacha_ready_at", 0.0)))
	active_quest = String(data.get("active_quest", ""))
	var saved_hero: String = String(data.get("selected_hero", ""))
	if saved_hero != "izumi" and saved_hero != "akari":
		if faction == "Дозорный":
			saved_hero = "akari"
		else:
			saved_hero = "izumi"
	selected_hero = saved_hero
	_refresh_hero_portrait()
	recalc_stats()
	var saved_hp: float = float(data.get("hp", max_hp))
	if saved_hp > 0.0:
		hp = clampf(saved_hp, 1.0, max_hp)
	dodge_charges = dodge_max_charges()
	skill_cd = [0.0, 0.0, 0.0]
	skill_max_cd = [1.0, 1.0, 1.0]


func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(20):
		var a: float = TAU * float(i) / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw() -> void:
	if in_boat:
		return
	var pal: Dictionary = WorldData.palette()
	var shadow_col: Color = pal["shadow"]
	var jump_ratio: float = clampf(jump_height / 90.0, 0.0, 1.0)
	_ellipse(Vector2(0.0, 15.0), 20.0 - jump_ratio * 7.0, 8.0 - jump_ratio * 2.5, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * (0.68 - jump_ratio * 0.25)))
	var body_y: float = -jump_height * 0.55 + sin(bob_time * 2.5) * 1.0
	var is_akari: bool = selected_hero == "akari"
	# Палитра героини: Идзуми — тёмно-синие/небесные волосы, светлая накидка, голубой акцент;
	# Акари — каштаново-коралловые волосы, светлая туника, коралловый акцент.
	var hair_main: Color = Color("#B65A3C") if is_akari else Color("#2B5FA8")
	var hair_light: Color = Color("#F08D70") if is_akari else Color("#6FC4F2")
	var outfit_col: Color = Color("#FFF1E2") if is_akari else Color("#EAF6FF")
	var accent_col: Color = Color("#FF7B6B") if is_akari else Color("#3FB4F0")
	var skin_col: Color = Color("#F2C9A0")
	if hit_flash > 0.0:
		outfit_col = Color("#FFFFFF")
		hair_main = hair_main.lightened(0.45)
		hair_light = Color("#FFFFFF")
		accent_col = accent_col.lightened(0.35)
	if flight_timer > 0.0:
		var glow: Color = Color("#FFE680")
		glow.a = 0.30
		draw_circle(Vector2(0.0, body_y), 42.0, glow)
		draw_arc(Vector2(0.0, body_y), 36.0, 0.0, TAU, 24, Color("#FFE680"), 3.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-8, body_y - 2), Vector2(-48, body_y - 22), Vector2(-26, body_y + 3)]), Color("#FFF2B8"))
		draw_colored_polygon(PackedVector2Array([Vector2(8, body_y - 2), Vector2(48, body_y - 22), Vector2(26, body_y + 3)]), Color("#FFF2B8"))
	if aura_active and bool(techniques.get("aura", false)):
		var aura_col: Color = Color("#7D51D6")
		aura_col.a = 0.28 + 0.08 * sin(bob_time * 4.0)
		draw_circle(Vector2(0.0, body_y), 34.0, aura_col)
		draw_arc(Vector2(0.0, body_y), 40.0, 0.0, TAU, 26, Color(0.12, 0.08, 0.20, 0.55), 5.0, true)
	# Вместо процедурной фигурки рисуем вырезанное фото героини (если файл есть).
	if _hero_portrait_key != normalize_hero(selected_hero):
		_refresh_hero_portrait()
	var use_portrait: bool = _hero_portrait != null
	if use_portrait:
		var ts: Vector2 = _hero_portrait.get_size()
		var target_h: float = 78.0
		var target_w: float = target_h * ts.x / maxf(ts.y, 1.0)
		if target_w > 92.0:
			target_w = 92.0
			target_h = target_w * ts.y / maxf(ts.x, 1.0)
		var prect: Rect2 = Rect2(-target_w * 0.5, body_y - target_h + 18.0, target_w, target_h)
		var mod_col: Color = Color("#FFFFFF")
		if hit_flash > 0.0:
			mod_col = Color(1.0, 0.70, 0.70, 1.0)
		draw_texture_rect(_hero_portrait, prect, false, mod_col)
	else:
		# Длинные пряди/хвост волос позади.
		if is_akari:
			_ellipse(Vector2(0.0, body_y - 13.0), 13.5, 11.0, hair_main)
		else:
			_ellipse(Vector2(-13.0, body_y - 12.0), 5.5, 15.0, hair_main)
			_ellipse(Vector2(13.0, body_y - 12.0), 5.5, 15.0, hair_main)
			_ellipse(Vector2(-13.0, body_y - 5.0), 3.2, 9.0, hair_light)
			_ellipse(Vector2(13.0, body_y - 5.0), 3.2, 9.0, hair_light)
		# Накидка/туника и силуэт тела.
		var cape_x: float = -facing.x * 5.0
		_ellipse(Vector2(cape_x, body_y + 5.0), 21.0, 25.0, outfit_col)
		if is_akari:
			# Лёгкая туника с коралловым поясом.
			_ellipse(Vector2(0.0, body_y + 6.0), 16.0, 21.0, outfit_col.darkened(0.04))
			draw_line(Vector2(-15.0, body_y + 6.0), Vector2(15.0, body_y + 8.0), accent_col, 4.0, true)
			draw_line(Vector2(-9.0, body_y - 2.0), Vector2(-2.0, body_y - 9.0), accent_col, 2.5, true)
		else:
			# Светлая накидка с голубой отделкой.
			_ellipse(Vector2(cape_x * 1.2, body_y + 9.0), 20.0, 21.0, Color("#FFFFFF"))
			draw_arc(Vector2(0.0, body_y + 1.0), 15.0, 0.35, PI - 0.35, 12, accent_col, 3.2, true)
			draw_line(Vector2(-14.0, body_y - 1.0), Vector2(-5.0, body_y + 12.0), accent_col, 2.5, true)
			draw_line(Vector2(14.0, body_y - 1.0), Vector2(5.0, body_y + 12.0), accent_col, 2.5, true)
		# Голова и волосы.
		draw_circle(Vector2(0.0, body_y - 23.0), 11.5, skin_col)
		draw_circle(Vector2(0.0, body_y - 25.5), 12.0, hair_main)
		draw_arc(Vector2(0.0, body_y - 26.0), 11.2, PI * 1.04, TAU * 0.96, 14, hair_light, 3.2, true)
		if is_akari:
			draw_circle(Vector2(9.5, body_y - 31.0), 3.6, accent_col)
			draw_circle(Vector2(9.5, body_y - 31.0), 1.6, Color("#FFE2C8"))
		else:
			draw_circle(Vector2(10.0, body_y - 32.0), 3.4, accent_col)
			draw_circle(Vector2(10.0, body_y - 32.0), 1.4, Color("#EAF6FF"))
		# Лицо: глаза и лёгкий румянец.
		draw_circle(Vector2(-6.0, body_y - 21.0), 2.6, Color(0.95, 0.55, 0.50, 0.28))
		draw_circle(Vector2(6.0, body_y - 21.0), 2.6, Color(0.95, 0.55, 0.50, 0.28))
		draw_circle(Vector2(facing.x * 3.5 - 3.5, body_y - 24.0 + facing.y * 2.0), 1.7, Color("#17232E"))
		draw_circle(Vector2(facing.x * 3.5 + 3.5, body_y - 24.0 + facing.y * 2.0), 1.7, Color("#17232E"))
	# Руки и меч.
	var hand_col: Color = skin_col
	if aura_active and bool(techniques.get("aura", false)):
		hand_col = Color("#8B5BD6")
		var dark_glow: Color = Color("#31185E")
		dark_glow.a = 0.65
		draw_circle(Vector2(-19, body_y + 2), 9.0, dark_glow)
		draw_circle(Vector2(19, body_y + 2), 9.0, dark_glow)
	if not use_portrait:
		draw_circle(Vector2(-18.0, body_y + 2.0), 5.5, hand_col)
		draw_circle(Vector2(18.0, body_y + 2.0), 5.5, hand_col)
	var sword_base: Vector2 = Vector2(18.0, body_y + 2.0)
	var sword_tip: Vector2 = sword_base + facing * (38.0 + float(weapon_level) * 2.0) + Vector2(-facing.y, facing.x) * 8.0
	draw_line(sword_base, sword_tip, Color("#E8F4FF"), 4.5, true)
	draw_line(sword_base - Vector2(facing.y, -facing.x) * 5.0, sword_base + Vector2(facing.y, -facing.x) * 5.0, Color("#F2B84B"), 2.5, true)
	# Визуал удара.
	if attack_anim > 0.0:
		var progress: float = 1.0 - clampf(attack_anim / 0.36, 0.0, 1.0)
		var col: Color = accent_col.lightened(0.45)
		if aura_active:
			col = Color("#B08CFF")
		col.a = clampf(attack_anim * 3.2, 0.0, 0.9)
		var radius: float = 55.0 + progress * 42.0
		draw_arc(Vector2(0.0, body_y), radius, facing.angle() - 1.1, facing.angle() + 1.1, 20, col, 7.0, true)
	# Плод в руке — единый процедурный рендерер.
	if current_fruit != "":
		FruitVisuals.draw_fruit_icon(self, current_fruit, Vector2(-20.0, body_y + 2.0), 34.0, bob_time)
