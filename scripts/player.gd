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
var eaten_fruit_id: String = ""
var held_fruit_id: String = ""
var fruit_mastery: Dictionary = {}
var sword_mastery: float = 0.0
var owned_swords: Array[String] = []
var equipped_sword: String = ""
const SLOT_NONE := -1
const SLOT_MELEE := 0
var active_slot: int = SLOT_NONE
var sword_skill_cd: Array[float] = [0.0, 0.0]
var sword_skill_max_cd: Array[float] = [1.0, 1.0]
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
# Проверка суши для воды: на суше достаточно ~12 раз/с вместо каждого физического такта.
var _water_in: bool = false
var _water_probe: float = 0.0
var bob_time: float = 0.0
var hit_flash: float = 0.0
var regen_timer: float = 4.0
var _redraw_accum: float = 0.0
var _aura_trail_timer: float = 0.0
var _hero_portrait: Texture2D = null
var _hero_portrait_key: String = ""
var _poly_buf: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
const HP_REGEN_DELAY := 4.0
const HP_REGEN_RATE := 0.02


static func normalize_hero(hero_id: String) -> String:
	if hero_id == "akari":
		return "akari"
	return "izumi"


static func hero_display_name(hero_id: String) -> String:
	if normalize_hero(hero_id) == "akari":
		return "Персик"
	return "Соболь"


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
	_refresh_hero_portrait()
	queue_redraw()


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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


func has_sword() -> bool:
	return equipped_sword != "" and not SwordData.sword(equipped_sword).is_empty()


## Количество ячеек хотбара без создания массивов/словарей.
func slot_count() -> int:
	var n: int = 1
	if has_sword() and owned_swords.has(equipped_sword):
		n += 1
	if eaten_fruit_id != "":
		n += 1
	if held_fruit_id != "":
		n += 1
	for sid in owned_swords:
		var s: String = String(sid)
		if s != "" and s != equipped_sword and not SwordData.sword(s).is_empty():
			n += 1
	return n


func slot_kind_at(index: int) -> String:
	if index < 0 or index >= slot_count():
		return ""
	if index == 0:
		return "fight"
	var cursor: int = 0
	if has_sword() and owned_swords.has(equipped_sword):
		cursor += 1
		if index == cursor:
			return "sword"
	if eaten_fruit_id != "":
		cursor += 1
		if index == cursor:
			return "fruit_eaten"
	if held_fruit_id != "":
		cursor += 1
		if index == cursor:
			return "fruit_held"
	for sid in owned_swords:
		var s: String = String(sid)
		if s != "" and s != equipped_sword and not SwordData.sword(s).is_empty():
			cursor += 1
			if index == cursor:
				return "sword"
	return ""


func slot_id_at(index: int) -> String:
	if index < 0 or index >= slot_count():
		return ""
	if index == 0:
		return ""
	var cursor: int = 0
	if has_sword() and owned_swords.has(equipped_sword):
		cursor += 1
		if index == cursor:
			return equipped_sword
	if eaten_fruit_id != "":
		cursor += 1
		if index == cursor:
			return eaten_fruit_id
	if held_fruit_id != "":
		cursor += 1
		if index == cursor:
			return held_fruit_id
	for sid in owned_swords:
		var s: String = String(sid)
		if s != "" and s != equipped_sword and not SwordData.sword(s).is_empty():
			cursor += 1
			if index == cursor:
				return s
	return ""


func find_slot(kind: String, id: String) -> int:
	if kind == "":
		return SLOT_NONE
	var n: int = slot_count()
	for i in range(n):
		if slot_kind_at(i) != kind:
			continue
		if kind == "fight" or slot_id_at(i) == id:
			return i
	return SLOT_NONE


func active_kind() -> String:
	return slot_kind_at(active_slot)


func active_id() -> String:
	return slot_id_at(active_slot)


## Строка режима для визуала/сети: "fight" | "sword" | "fruit" | "".
func active_mode() -> String:
	var k: String = active_kind()
	if k == "fight":
		return "fight"
	if k == "sword":
		return "sword"
	if k == "fruit_eaten":
		return "fruit"
	return ""


func get_active_skill_count() -> int:
	var k: String = active_kind()
	if k == "sword":
		return 2
	if k == "fruit_eaten":
		return 3
	return 0


func can_select_slot(index: int) -> bool:
	if index == SLOT_NONE:
		return true
	if index < 0 or index >= slot_count():
		return false
	var k: String = slot_kind_at(index)
	if k == "" or k == "fruit_held":
		return false
	if k == "sword":
		return has_sword() and slot_id_at(index) == equipped_sword
	return true


func select_slot(index: int) -> bool:
	if index == SLOT_NONE:
		if active_slot == SLOT_NONE:
			return true
		active_slot = SLOT_NONE
		combo_index = 0
		combo_window = 0.0
		attack_lock = 0.0
		queue_redraw()
		return true
	if not can_select_slot(index):
		return false
	if active_slot == index:
		return true
	active_slot = index
	combo_index = 0
	combo_window = 0.0
	attack_lock = 0.0
	queue_redraw()
	return true


## Тап по активному слоту снимает выбор (-1), тап по неактивному — включает.
func toggle_slot(index: int) -> bool:
	if index >= 0 and active_slot == index:
		return select_slot(SLOT_NONE)
	return select_slot(index)


## Пересчёт индекса после смены экипировки/плодов в сумке.
func revalidate_active_slot(prefer_kind: String = "", prefer_id: String = "") -> void:
	if prefer_kind != "":
		active_slot = find_slot(prefer_kind, prefer_id)
		return
	if active_slot < 0:
		return
	var k: String = slot_kind_at(active_slot)
	if k == "" or k == "fruit_held":
		active_slot = SLOT_NONE
	elif k == "sword" and not has_sword():
		active_slot = SLOT_NONE
	elif k == "fruit_eaten" and current_fruit == "":
		active_slot = SLOT_NONE


func is_ice_trident_mode() -> bool:
	return active_kind() == "fruit_eaten" and current_fruit == "ice"


func get_sword_skill_cooldown(slot: int) -> float:
	if slot < 0 or slot >= sword_skill_cd.size():
		return 0.0
	return sword_skill_cd[slot]


func get_active_skill_info(slot: int) -> Dictionary:
	var ak: String = active_kind()
	if ak == "sword":
		var sdata: Dictionary = SwordData.sword(equipped_sword)
		if sdata.is_empty():
			return {}
		var sskills: Array = sdata.get("skills", []) as Array
		if slot < 0 or slot >= sskills.size():
			return {}
		var sw_sk: Dictionary = (sskills[slot] as Dictionary).duplicate()
		sw_sk["name"] = String(sw_sk.get("name", "Навык"))
		sw_sk["locked"] = false
		sw_sk["source"] = "sword"
		sw_sk["color"] = sw_sk.get("color", sdata.get("color", Color("#8CCBFF")))
		if slot < sword_skill_cd.size():
			sw_sk["cd"] = sword_skill_cd[slot]
			sw_sk["cd_max"] = maxf(0.01, float(sword_skill_max_cd[slot]))
		return sw_sk
	if ak == "fruit_eaten" and current_fruit != "":
		var fdata: Dictionary = FruitData.fruit(current_fruit)
		if fdata.is_empty():
			return {}
		var fskills: Array = fdata.get("skills", []) as Array
		if slot < 0 or slot >= fskills.size():
			return {}
		var fsk: Dictionary = (fskills[slot] as Dictionary).duplicate()
		var mastery: float = get_fruit_mastery(current_fruit)
		fsk["locked"] = mastery < FruitData.mastery_threshold(slot)
		fsk["source"] = "fruit"
		fsk["color"] = fdata.get("color", Color("#8CCBFF"))
		var aim: Dictionary = FruitData.aim_info(String(fsk.get("kind", "")))
		fsk["aim"] = String(aim.get("type", "aoe"))
		fsk["range"] = float(aim.get("range", 150.0))
		fsk["radius"] = float(aim.get("radius", 0.0))
		fsk["half_angle"] = float(aim.get("half_angle", 0.0))
		if slot < skill_cd.size():
			fsk["cd"] = skill_cd[slot]
			fsk["cd_max"] = maxf(0.01, float(skill_max_cd[slot]))
		return fsk
	return {}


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
	var prev_kind: String = active_kind()
	var prev_id: String = active_id()
	current_fruit = fruit_id
	eaten_fruit_id = fruit_id
	if fruit_id != "" and not fruit_mastery.has(fruit_id):
		fruit_mastery[fruit_id] = 0.0
	for i in range(3):
		skill_cd[i] = 0.0
		skill_max_cd[i] = 1.0
	if prev_kind == "fruit_eaten":
		active_slot = find_slot("fruit_eaten", fruit_id) if fruit_id != "" else SLOT_NONE
	elif prev_kind != "":
		revalidate_active_slot(prev_kind, prev_id)
	queue_redraw()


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
					if not game.dialogue_open:
						try_dash()
				KEY_SPACE:
					if not game.dialogue_open:
						try_jump()
				KEY_Z:
					if not game.dialogue_open:
						use_skill(0)
				KEY_X:
					if not game.dialogue_open:
						use_skill(1)
				KEY_C:
					if not game.dialogue_open:
						use_skill(2)
				KEY_E, KEY_F:
					if not game.dialogue_open:
						game.try_interact()
				KEY_J, KEY_K:
					if not game.dialogue_open:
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
	for i in range(2):
		if sword_skill_cd[i] > 0.0:
			sword_skill_cd[i] = maxf(0.0, sword_skill_cd[i] - delta)
	if active_slot >= 0:
		var ak: String = active_kind()
		if ak == "" or (ak == "sword" and not has_sword()) or (ak == "fruit_eaten" and current_fruit == "") or (ak == "fruit_held" and held_fruit_id == ""):
			active_slot = SLOT_NONE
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
	# Форсированная перерисовка только на боевых анимациях; ходьба — 20 Гц, покой — 10 Гц.
	var force_fx: bool = attack_anim > 0.0 or hit_flash > 0.0 or dash_timer > 0.0 or flight_timer > 0.0
	var moving: bool = velocity.length() > 0.1 or jump_height > 0.0 or combo_window > 0.0
	_tick_visual(delta, force_fx, moving)


## Перерисовка игрока только при смене состояния/анимации: в покое 10 Гц, в движении 20 Гц.
func _tick_visual(delta: float, force: bool = false, moving: bool = false) -> void:
	if force:
		_redraw_accum = 0.0
		queue_redraw()
		return
	_redraw_accum += delta
	var interval: float = 0.05 if moving else 0.1
	if _redraw_accum >= interval:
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
	if not _water_in:
		_water_probe -= delta
		if _water_probe > 0.0:
			return
		_water_probe = 0.08
		if game.is_on_land(global_position):
			water_tick = 0.0
			return
		_water_in = true
	else:
		if game.is_on_land(global_position):
			_water_in = false
			_water_probe = 0.08
			water_tick = 0.0
			return
	if flight_timer > 0.0:
		_water_in = false
		_water_probe = 0.08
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
	if in_boat or game == null or game.is_modal_open() or game.dialogue_open or not game.game_started or dead:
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
	if game.fx != null:
		game.fx.spawn_dash(global_position, dash_dir, tcol, 96.0)
	if instinct_active or bool(techniques.get("instinct", false)):
		game.fx.spawn_instinct_ring(global_position, hcol.lightened(0.18), 84.0 if instinct_active else 66.0, 0.36)


func try_jump() -> void:
	if in_boat or game == null or game.is_modal_open() or game.dialogue_open or not game.game_started or dead:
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
	if in_boat or game == null or game.is_modal_open() or game.dialogue_open or not game.game_started or dead or attack_lock > 0.06:
		return
	var slot_mode: String = active_kind()
	if slot_mode == "sword" and not has_sword():
		active_slot = SLOT_NONE
		slot_mode = "fight"
	elif slot_mode == "fruit_eaten" and current_fruit == "":
		active_slot = SLOT_NONE
		slot_mode = "fight"
	elif slot_mode == "fruit_held" or slot_mode == "":
		slot_mode = "fight"
	var source_mode: String = "sword" if slot_mode == "sword" else ("fruit" if slot_mode == "fruit_eaten" else "fight")
	if combo_window > 0.0:
		combo_index = (combo_index + 1) % 3
	else:
		combo_index = 0
	combo_window = 0.72
	var is_ice: bool = slot_mode == "fruit_eaten" and current_fruit == "ice"
	var base_dmg: float = 16.0 + float(level) * 1.55
	var atk_range: float = 98.0
	var slash_col: Color = Color("#E6F1FC")
	var element: String = "physical"
	var lock_time: float = 0.25
	var range_mult: float = 1.0
	var dmg_mult: float = 1.0
	var stat_gain_sword: bool = false
	match slot_mode:
		"sword":
			var sdata: Dictionary = SwordData.sword(equipped_sword)
			if sdata.is_empty():
				active_slot = SLOT_NONE
				return
			base_dmg = float(sdata.get("damage", 26.0)) + float(level) * 1.2 + float(int(stats.get("sword", 1))) * 4.2 + sword_mastery * 0.16 + float(weapon_level) * 4.0
			atk_range = float(sdata.get("range", 118.0))
			slash_col = sdata.get("color", Color("#E6F1FC")) as Color
			lock_time = 0.21
			range_mult = 1.0
			dmg_mult = 1.12
			stat_gain_sword = true
		"fruit_eaten":
			var fdata: Dictionary = FruitData.fruit(current_fruit)
			base_dmg = 14.0 + float(level) * 1.3 + float(int(stats.get("fruit", 1))) * 3.6 + get_fruit_mastery(current_fruit) * 0.12
			atk_range = 108.0
			slash_col = fdata.get("color", Color("#8CCBFF")) as Color
			element = "ice" if current_fruit == "ice" else "physical"
			lock_time = 0.20
			if is_ice:
				atk_range = 122.0
				slash_col = Color("#7CE8FF")
				lock_time = 0.16
		_:
			base_dmg = 16.0 + float(level) * 1.55 + float(int(stats.get("melee", 1))) * 3.1 + float(weapon_level) * 1.5
			atk_range = 98.0
			slash_col = Color("#E6F1FC")
			lock_time = 0.19
			range_mult = 1.0
	match combo_index:
		1:
			dmg_mult *= 1.16
			lock_time += 0.02
		2:
			dmg_mult *= 1.68
			range_mult *= 1.22
			lock_time += 0.08
	if is_ice:
		slash_col = Color("#E6FBFF")
	if aura_active:
		base_dmg *= 1.30
	atk_range *= range_mult
	var dmg: float = base_dmg * dmg_mult
	if game.fx != null:
		dmg *= game.fx.series_damage_mult()
		game.fx.register_series_hit()
	attack_lock = lock_time
	attack_anim = maxf(0.18, lock_time + 0.04)
	attack_timer = attack_lock
	var third_opens: bool = combo_index == 2 and (slot_mode == "fight" or is_ice)
	var hit_any: bool = false
	var hit_pos: Vector2 = global_position + facing * atk_range * 0.62
	var got_hit_pos: bool = false
	var ei: int = game.enemies.size() - 1
	while ei >= 0:
		var enemy: Enemy = game.enemies[ei]
		ei -= 1
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		var to_e: Vector2 = enemy.global_position - global_position
		var reach: float = atk_range + enemy.body_radius
		if to_e.length_squared() <= reach * reach:
			if to_e.length_squared() < 48.0 * 48.0 or facing.dot(to_e.normalized()) > 0.20:
				var kb: Vector2 = to_e.normalized() * (155.0 if combo_index == 2 else 72.0)
				enemy.take_damage(dmg, element, kb, 0.0, 0.18 if combo_index == 2 else 0.0, source_mode, third_opens, false)
				hit_any = true
				if not got_hit_pos:
					hit_pos = enemy.global_position
					got_hit_pos = true
				if stat_gain_sword:
					sword_mastery += 0.55
	if game.net != null:
		if game.net.hit_rivals_cone(global_position, facing, atk_range, 0.75, dmg, source_mode):
			hit_any = true
		game.net.hit_remote_players_cone(global_position, facing, atk_range, 0.75, dmg)
	if hit_any and game.fx != null:
		game.fx.spawn_burst(hit_pos, slash_col.lightened(0.25), 5, 150.0)
		if slot_mode == "sword":
			game.fx.spawn_cross_spark(hit_pos, slash_col.lightened(0.35), 28.0)
		elif is_ice:
			game.fx.spawn_spark(hit_pos, Color("#E6FBFF"), 4.0, 0.32)
	if is_ice:
		# Ледяной трезубец: сияющие трёхзубые росчерки #7CE8FF / #E6FBFF.
		game.fx.spawn_burst(global_position + facing * 42.0, Color("#E6FBFF"), 6, 150.0)
	if slot_mode == "fight":
		# Борьба: полусферы давления у кулака, кольца в точке попадания,
		# 3-й удар — двойной кратер давления, hitstop 0.04 с и тряска 0.07 с, без следов клинка.
		game.fx.spawn_melee_hit(global_position + facing * 20.0, facing, slash_col, atk_range, combo_index == 2, hit_pos)
		if combo_index == 2:
			game.fx.spawn_shockwave(hit_pos, slash_col.lightened(0.12), atk_range * 1.1, 0.4)
			game.hitstop(0.04)
			game.shake_camera(0.07, 8.5)
	elif slot_mode == "sword":
		var sw_off: float = 0.0
		if combo_index == 1:
			sw_off = 0.46
		elif combo_index == 2:
			sw_off = -0.58
		if combo_index == 2:
			game.fx.spawn_slash(global_position + facing * 22.0, facing.angle() + sw_off, slash_col, atk_range * 1.18, 1.75, 0.30)
			game.fx.spawn_slash(global_position + facing * 14.0, facing.angle() - sw_off * 0.6, slash_col.lightened(0.35), atk_range * 0.92, 1.35, 0.26)
			game.fx.spawn_shockwave(global_position, slash_col.lightened(0.12), atk_range * 1.12, 0.38)
			game.fx.spawn_ring(global_position, slash_col, atk_range * 0.72, 0.26)
			game.shake_camera(0.07, 7.5)
		else:
			game.fx.spawn_slash(global_position + facing * 24.0, facing.angle() + sw_off, slash_col, atk_range, 1.12, 0.23)
	else:
		if combo_index == 2:
			game.fx.spawn_slash(global_position + facing * 22.0, facing.angle(), slash_col, atk_range * 1.18, 2.35, 0.34)
			game.fx.spawn_slash(global_position + facing * 14.0, facing.angle() - 0.35, slash_col.lightened(0.35), atk_range * 0.86, 1.55, 0.28)
			game.fx.spawn_shockwave(global_position, slash_col.lightened(0.12), atk_range * 1.16, 0.42)
			game.fx.spawn_ring(global_position, slash_col, atk_range * 0.78, 0.28)
			game.shake_camera(0.08, 8.5)
		else:
			game.fx.spawn_slash(global_position + facing * 24.0, facing.angle(), slash_col, atk_range, 1.25, 0.23)
		if is_ice:
			game.fx.spawn_slash(global_position + facing * 18.0, facing.angle() + 0.10, Color("#7CE8FF"), atk_range * 0.82, 1.45, 0.20)
	game.save_game()


func use_skill(slot: int, aim_dir: Vector2 = Vector2.ZERO, aim_point: Vector2 = Vector2.INF) -> void:
	if in_boat or game == null or game.is_modal_open() or game.dialogue_open or not game.game_started or dead:
		return
	if slot < 0 or slot > 2:
		return
	var ak: String = active_kind()
	if ak == "sword":
		_use_sword_skill(slot, aim_dir, aim_point)
		return
	if ak != "fruit_eaten" or current_fruit == "":
		if ak == "fruit_held":
			game.hud.toast("Съешьте плод из сумки, чтобы открыть его навыки")
		else:
			game.hud.toast("Выберите слот меча или съеденного плода")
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
	var aim: Dictionary = FruitData.aim_info(String(sk.get("kind", "")))
	var srange: float = float(aim.get("range", 150.0))
	var dir: Vector2 = aim_dir
	if dir.length() < 0.05:
		dir = game.get_auto_aim_direction(global_position, srange)
	if dir.length() < 0.05:
		dir = _read_move_input()
	if dir.length() > 0.12:
		dir = dir.normalized()
		facing = dir
	else:
		dir = facing
	var point: Vector2 = aim_point
	if point == Vector2.INF and String(aim.get("type", "aoe")) == "aoe":
		point = game.resolve_aim_point(global_position, dir, srange)
	var cd: float = float(sk.get("cooldown", 3.0))
	skill_cd[slot] = cd
	skill_max_cd[slot] = cd
	var before_mastery: float = mastery
	add_fruit_mastery(current_fruit, 1.5)
	game.cast_fruit_skill(current_fruit, slot, global_position, dir, self, point)
	for check_slot in range(3):
		var th: float = FruitData.mastery_threshold(check_slot)
		if before_mastery < th and get_fruit_mastery(current_fruit) >= th:
			var unlocked_name: String = String(((skills[check_slot] as Dictionary).get("name", "Навык")))
			game.hud.toast("Открыт навык: %s" % unlocked_name)
	game.save_game()


func _use_sword_skill(slot: int, aim_dir: Vector2, aim_point: Vector2) -> void:
	if slot < 0 or slot > 1:
		return
	var sdata: Dictionary = SwordData.sword(equipped_sword)
	if sdata.is_empty():
		game.hud.toast("Сначала купите меч у Дилера мечей")
		return
	var sskills: Array = sdata.get("skills", []) as Array
	if slot >= sskills.size():
		return
	var sk: Dictionary = sskills[slot] as Dictionary
	var cd: float = float(sk.get("cooldown", 3.0))
	if slot >= sword_skill_cd.size():
		return
	if sword_skill_cd[slot] > 0.0:
		game.hud.toast("Навык меча перезаряжается: %.1f с" % sword_skill_cd[slot])
		return
	var srange: float = float(sk.get("range", 300.0))
	var dir: Vector2 = aim_dir
	if dir.length() < 0.05:
		dir = game.get_auto_aim_direction(global_position, srange)
	if dir.length() < 0.05:
		dir = _read_move_input()
	if dir.length() > 0.12:
		dir = dir.normalized()
		facing = dir
	else:
		dir = facing
	var point: Vector2 = aim_point
	if point == Vector2.INF and String(sk.get("aim", "linear")) == "aoe":
		point = game.resolve_aim_point(global_position, dir, srange)
	sword_skill_cd[slot] = cd
	sword_skill_max_cd[slot] = cd
	sword_mastery += 1.4
	game.cast_sword_skill(equipped_sword, slot, global_position, dir, self, point)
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
	reset_physics_interpolation()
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


## Возврат всех вложенных очков характеристик к базовому уровню 1.
func reset_stats() -> bool:
	if stats.is_empty():
		return false
	var refunded: int = 0
	for key in ["melee", "defense", "sword", "fruit"]:
		var cur: int = int(stats.get(key, 1))
		if cur > 1:
			refunded += cur - 1
			stats[key] = 1
	if refunded <= 0:
		return false
	stat_points += refunded
	recalc_stats()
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
	reset_physics_interpolation()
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
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	queue_redraw()
	invuln_timer = maxf(invuln_timer, 0.5)
	if game != null:
		game.hud.toast("Высадка на берег")
		game.save_game()


func to_save_dict() -> Dictionary:
	return {
		"version": 2,
		"level": level,
		"xp": xp,
		"coins": coins,
		"faction": faction,
		"stats": stats.duplicate(true),
		"stat_points": stat_points,
		"current_fruit": current_fruit,
		"eaten_fruit_id": eaten_fruit_id,
		"held_fruit_id": held_fruit_id,
		"fruit_mastery": fruit_mastery.duplicate(true),
		"sword_mastery": sword_mastery,
		"owned_swords": Array(owned_swords),
		"equipped_sword": equipped_sword,
		"active_slot": active_slot,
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
	var raw_faction: String = String(data.get("faction", ""))
	if raw_faction == "Пират" or raw_faction == "Дозорный":
		faction = raw_faction
	else:
		faction = ""
	stat_points = maxi(0, int(data.get("stat_points", 0)))
	var saved_stats: Dictionary = data.get("stats", {}) as Dictionary
	for key in ["melee", "defense", "sword", "fruit"]:
		stats[key] = maxi(1, int(saved_stats.get(key, 1)))
	current_fruit = String(data.get("eaten_fruit_id", data.get("current_fruit", "")))
	if current_fruit == "" or FruitData.fruit(current_fruit).is_empty():
		current_fruit = ""
	eaten_fruit_id = current_fruit
	held_fruit_id = String(data.get("held_fruit_id", ""))
	if held_fruit_id == "" or FruitData.fruit(held_fruit_id).is_empty():
		held_fruit_id = ""
	fruit_mastery = {}
	var saved_mastery: Dictionary = data.get("fruit_mastery", {}) as Dictionary
	for key in saved_mastery.keys():
		fruit_mastery[String(key)] = maxf(0.0, float(saved_mastery[key]))
	sword_mastery = maxf(0.0, float(data.get("sword_mastery", 0.0)))
	owned_swords = []
	var saved_swords: Array = data.get("owned_swords", []) as Array
	for item in saved_swords:
		var sid: String = String(item)
		if sid != "" and not SwordData.sword(sid).is_empty() and not owned_swords.has(sid):
			owned_swords.append(sid)
	equipped_sword = String(data.get("equipped_sword", ""))
	if equipped_sword != "" and not owned_swords.has(equipped_sword):
		equipped_sword = ""
	# При входе слот всегда снят (-1): игрок сам включает нужный тап по хотбару.
	active_slot = SLOT_NONE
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
	sword_skill_cd = [0.0, 0.0]
	sword_skill_max_cd = [1.0, 1.0]


## Овал без создания массивов в _draw(): круг + боковые сглаживающие круги.
func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	draw_circle(center, minf(rx, ry), color)
	if rx > ry * 1.12:
		var off: float = rx - ry
		var steps: int = 4
		for i in range(1, steps + 1):
			var t: float = float(i) / float(steps + 1)
			var x: float = off * t
			var r2: float = ry * sqrt(maxf(0.0, 1.0 - t * t))
			if r2 > 0.5:
				draw_circle(center + Vector2(x, 0.0), r2, color)
				draw_circle(center - Vector2(x, 0.0), r2, color)


func _poly3(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	_poly_buf[0] = a
	_poly_buf[1] = b
	_poly_buf[2] = c
	draw_colored_polygon(_poly_buf, color)


func _draw() -> void:
	if in_boat:
		return
	var pal: Dictionary = WorldData.palette()
	var shadow_col: Color = pal["shadow"]
	var jump_ratio: float = clampf(jump_height / 90.0, 0.0, 1.0)
	_ellipse(Vector2(0.0, 15.0), 20.0 - jump_ratio * 7.0, 8.0 - jump_ratio * 2.5, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * (0.68 - jump_ratio * 0.25)))
	var body_y: float = -jump_height * 0.55 + sin(bob_time * 2.5) * 1.0
	var is_akari: bool = selected_hero == "akari"
	var accent_col: Color = Color("#FF7B6B") if is_akari else Color("#3FB4F0")
	if hit_flash > 0.0:
		accent_col = accent_col.lightened(0.35)
	if flight_timer > 0.0:
		var glow: Color = Color("#FFE680")
		glow.a = 0.30
		draw_circle(Vector2(0.0, body_y), 42.0, glow)
		draw_arc(Vector2(0.0, body_y), 36.0, 0.0, TAU, 16, Color("#FFE680"), 3.0, true)
		_poly3(Vector2(-8, body_y - 2), Vector2(-48, body_y - 22), Vector2(-26, body_y + 3), Color("#FFF2B8"))
		_poly3(Vector2(8, body_y - 2), Vector2(48, body_y - 22), Vector2(26, body_y + 3), Color("#FFF2B8"))
	if aura_active and bool(techniques.get("aura", false)):
		var aura_col: Color = Color("#7D51D6")
		aura_col.a = 0.28 + 0.08 * sin(bob_time * 4.0)
		draw_circle(Vector2(0.0, body_y), 34.0, aura_col)
		draw_arc(Vector2(0.0, body_y), 40.0, 0.0, TAU, 16, Color(0.12, 0.08, 0.20, 0.55), 5.0, true)
	# Чубрик: тело рисуется всегда, руки — только в слоте [1] «Борьба».
	var mode: String = active_kind()
	var atk_total: float = 0.30 if (mode == "fruit_eaten" and current_fruit == "ice") else (0.32 if mode == "sword" else 0.27)
	var base: Vector2 = Vector2(0.0, body_y + 18.0)
	ChubrikVisuals.draw_chubrik(self, base, 1.0, selected_hero, facing, bob_time, mode, combo_index, attack_anim, atk_total, hit_flash)
	var fwd: Vector2 = facing if facing.length() > 0.1 else Vector2.RIGHT
	fwd = fwd.normalized()
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var hand_r: Vector2 = Vector2(19.0, body_y + 2.0)
	var hand_l: Vector2 = Vector2(-19.0, body_y + 2.0)
	if mode == "sword" and equipped_sword != "":
		var sdata: Dictionary = SwordData.sword(equipped_sword)
		var scol: Color = sdata.get("color", Color("#E8F4FF")) as Color
		match equipped_sword:
			"iron_mace":
				var m_len: float = 52.0 + float(weapon_level) * 1.5
				draw_line(hand_r, hand_r + fwd * m_len, Color("#8C7A66"), 5.0, true)
				draw_circle(hand_r + fwd * m_len + side * 2.0, 10.5, scol)
				draw_circle(hand_r + fwd * m_len - fwd * 2.0, 6.0, scol.lightened(0.25))
			"pipe":
				var p_len: float = 66.0 + float(weapon_level) * 1.5
				draw_line(hand_r, hand_r + fwd * p_len, scol, 8.0, true)
				draw_line(hand_r - side * 5.0, hand_r + side * 5.0, scol.darkened(0.25), 6.0, true)
				draw_circle(hand_r + fwd * p_len, 6.5, scol.lightened(0.35))
			"bo_staff":
				var b_len: float = 74.0 + float(weapon_level) * 1.5
				draw_line(hand_r - fwd * 24.0, hand_r + fwd * b_len, Color("#C9A86A"), 4.3, true)
				draw_line(hand_r + fwd * b_len, hand_r + fwd * (b_len + 10.0), scol, 3.0, true)
				draw_circle(hand_r + fwd * (b_len + 12.0), 4.5, scol.lightened(0.3))
				draw_circle(hand_r - fwd * 24.0, 3.8, Color("#FFE680"))
			"trident":
				_draw_trident(hand_r, fwd, side, 58.0 + float(weapon_level) * 1.5, Color("#7CE8FF"), Color("#E6FBFF"))
			"twin_blades":
				var t_len: float = 36.0 + float(weapon_level) * 1.2
				draw_line(hand_r, hand_r + fwd * t_len + side * 5.0, scol, 3.6, true)
				draw_line(hand_l, hand_l + fwd * t_len - side * 5.0, scol.lightened(0.15), 3.6, true)
			"triple_katana":
				var k_len: float = 48.0 + float(weapon_level) * 1.4
				draw_line(hand_r, hand_r + fwd * k_len + side * 7.0, scol, 3.2, true)
				draw_line(hand_r, hand_r + fwd * (k_len + 4.0), scol.lightened(0.2), 3.4, true)
				draw_line(hand_r, hand_r + fwd * k_len - side * 7.0, scol.darkened(0.12), 3.2, true)
			"cutlass":
				var c_len: float = 46.0 + float(weapon_level) * 1.5
				var c_mid: Vector2 = hand_r + fwd * (c_len * 0.55)
				var c_tip: Vector2 = hand_r + fwd * c_len + side * 10.0
				draw_line(hand_r, c_mid, scol, 5.0, true)
				draw_line(c_mid, c_tip, scol.lightened(0.2), 4.2, true)
				draw_arc(hand_r + fwd * 2.0, 7.0, fwd.angle() + PI * 0.5, fwd.angle() + PI * 1.35, 10, Color("#F2B84B"), 2.4, true)
			"spirit_blade":
				var sp_len: float = 54.0 + float(weapon_level) * 2.0
				var sp_glow: Color = scol
				sp_glow.a = 0.32
				draw_line(hand_r, hand_r + fwd * sp_len + side * 6.0, sp_glow, 14.0, true)
				draw_line(hand_r, hand_r + fwd * sp_len + side * 6.0, scol, 4.8, true)
				draw_circle(hand_r, 5.0, Color("#FFE680"))
			_:
				var s_len: float = 46.0 + float(weapon_level) * 2.0
				draw_line(hand_r, hand_r + fwd * s_len + side * 6.0, scol, 4.4, true)
				draw_line(hand_r, hand_r + fwd * s_len + side * 8.0, scol.lightened(0.4), 1.6, true)
				draw_line(hand_r - side * 5.0, hand_r + side * 5.0, Color("#F2B84B"), 2.5, true)
	elif mode == "fruit_eaten" and current_fruit == "ice":
		_draw_trident(hand_r, fwd, side, 50.0 + float(weapon_level) * 1.5, Color("#7CE8FF"), Color("#E6FBFF"))
	elif mode == "fruit_eaten" and current_fruit != "":
		FruitVisuals.draw_fruit_icon(self, current_fruit, Vector2(-21.0, body_y + 2.0), 34.0, bob_time)
	# Руки чубрика рисует ChubrikVisuals: ровно две (левая и правая) только на слоте «Борьба»,
	# на слотах меча и плода руки полностью скрыты. Процедурные руки здесь не дублируются.
	# Визуал удара: без следов клинка в «Борьбе» (там работают сферы давления VFX).
	if attack_anim > 0.0 and (mode == "sword" or mode == "fruit_eaten"):
		var progress: float = 1.0 - clampf(attack_anim / atk_total, 0.0, 1.0)
		var col: Color = accent_col.lightened(0.45)
		if mode == "fruit_eaten" and current_fruit == "ice":
			col = Color("#7CE8FF")
		elif mode == "sword":
			col = (SwordData.sword(equipped_sword).get("color", Color("#E8F4FF")) as Color).lightened(0.15)
		elif mode == "fruit_eaten" and current_fruit != "":
			col = (FruitData.fruit(current_fruit).get("color", accent_col) as Color).lightened(0.3)
		if aura_active:
			col = Color("#B08CFF")
		col.a = clampf(attack_anim * 3.2, 0.0, 0.9)
		var radius: float = 55.0 + progress * 42.0
		draw_arc(Vector2(0.0, body_y), radius, facing.angle() - 1.1, facing.angle() + 1.1, 14, col, 7.0, true)
func _draw_trident(hand: Vector2, fwd: Vector2, side: Vector2, shaft_len: float, col_a: Color, col_b: Color) -> void:
	# Древко и трёхзубая кристальная головка.
	var glow: Color = col_a
	glow.a = 0.26
	draw_line(hand - fwd * 18.0, hand + fwd * shaft_len, glow, 9.0, true)
	draw_line(hand - fwd * 18.0, hand + fwd * shaft_len, col_a, 3.6, true)
	var head: Vector2 = hand + fwd * shaft_len
	draw_line(head - side * 10.0, head + fwd * 16.0 - side * 10.0, col_a, 3.4, true)
	draw_line(head + side * 10.0, head + fwd * 16.0 + side * 10.0, col_a, 3.4, true)
	draw_line(head, head + fwd * 24.0, col_b, 4.2, true)
	# Кристальные наконечники (общий буфер без аллокаций в _draw).
	_poly3(head + fwd * 34.0, head + fwd * 20.0 - side * 5.0, head + fwd * 20.0 + side * 5.0, col_b)
	_poly3(head + fwd * 25.0 - side * 10.0, head + fwd * 12.0 - side * 14.0, head + fwd * 12.0 - side * 6.0, col_a)
	_poly3(head + fwd * 25.0 + side * 10.0, head + fwd * 12.0 + side * 14.0, head + fwd * 12.0 + side * 6.0, col_a)
	draw_circle(head, 4.0, col_b)
