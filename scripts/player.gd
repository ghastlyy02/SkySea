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
var skill_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var skill_max_cd: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0]
# --- Dragon (East): энергия, Fury Meter, формы и кинематика ---
const FORM_BASE := 0
const FORM_HYBRID := 1
const FORM_EAST := 2
const DRAGON_ID := "dragon_east"
const FURY_MAX := 100.0
const FURY_ORANGE := 50.0
const FURY_HYBRID_COST := 15.0
const FURY_EAST_COST := 30.0
const ENERGY_MAX := 100.0
const ENERGY_REGEN := 8.5
var energy: float = ENERGY_MAX
var max_energy: float = ENERGY_MAX
var dragon_form: int = FORM_BASE
var dragon_prev_form: int = FORM_BASE
var fury: float = 0.0
var attack_held: bool = false
var _dragon_vis: DragonVisuals = DragonVisuals.new()
var _dragon_vis_active: bool = false
var _z_key_pending: bool = false
var _z_key_time: float = 0.0
var _z_key_fired: bool = false
var _fury_toast_cd: float = 0.0
var dragon_loop_timer: float = 0.0
var dragon_loop_angle: float = 0.0
var dragon_loop_center: Vector2 = Vector2.ZERO
var dragon_loop_start: Vector2 = Vector2.ZERO
var dragon_loop_end: Vector2 = Vector2.ZERO
var dragon_loop_time: float = 0.0
var dragon_loop_duration: float = 0.6
var dragon_loop_radius: float = 74.0
# Визуальный подъём дракона над землёй (X-вихрь и C-подъём): тело рисуется выше,
# тень под ним сжимается и бледнеет. Позиция игрока остаётся в плоскости земли.
var dragon_lift: float = 0.0
var dragon_loop_sign: float = 1.0
var dragon_loop_turns: float = 2.0
var dragon_loop_lift: float = 78.0
var dragon_loop_orbit: float = 58.0
var dragon_loop_exit: Vector2 = Vector2.ZERO
var dragon_loop_prev: Vector2 = Vector2.ZERO
var dragon_loop_prev_lift: float = 0.0
# C East: медленный круговой подъём вокруг origin с плавным расширением радиуса,
# затем сведение в центр и спуск.
var dragon_rise_timer: float = 0.0
var dragon_rise_time: float = 0.0
var dragon_rise_duration: float = 2.2
var dragon_rise_angle: float = 0.0
var dragon_rise_center: Vector2 = Vector2.ZERO
var dragon_rise_radius: float = 96.0
var dragon_rise_lift: float = 118.0
var dragon_rise_sign: float = 1.0
var dragon_rise_prev: Vector2 = Vector2.ZERO
var dragon_rise_prev_lift: float = 0.0
var dragon_soar_timer: float = 0.0
var dragon_soar_duration: float = 0.34
var dragon_soar_dir: Vector2 = Vector2.RIGHT
var dragon_soar_start: Vector2 = Vector2.ZERO
var dragon_soar_end: Vector2 = Vector2.ZERO
var dragon_soar_prev: Vector2 = Vector2.ZERO
var dragon_soar_east: bool = false
var _soar_trail_timer: float = 0.0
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
		if current_fruit == DRAGON_ID:
			return 5
		return 3
	return 0


func is_dragon_east_form() -> bool:
	return current_fruit == DRAGON_ID and dragon_form == FORM_EAST


func can_select_slot(index: int) -> bool:
	if index == SLOT_NONE:
		return true
	if index < 0 or index >= slot_count():
		return false
	var k: String = slot_kind_at(index)
	if k == "" or k == "fruit_held":
		return false
	if is_dragon_east_form() and k != "fruit_eaten":
		return false
	if k == "sword":
		return has_sword() and slot_id_at(index) == equipped_sword
	return true


func select_slot(index: int) -> bool:
	if index == SLOT_NONE:
		if is_dragon_east_form():
			if game != null and game.hud != null:
				game.hud.toast("Monarch's Scales: оружие и стили заблокированы")
			return false
		if active_slot == SLOT_NONE:
			return true
		active_slot = SLOT_NONE
		combo_index = 0
		combo_window = 0.0
		attack_lock = 0.0
		queue_redraw()
		return true
	if not can_select_slot(index):
		if is_dragon_east_form() and game != null and game.hud != null:
			game.hud.toast("Monarch's Scales: оружие и стили заблокированы")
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
		fsk["locked"] = mastery < FruitData.mastery_threshold(slot, current_fruit)
		var e_cost: float = float(fsk.get("energy", 0.0))
		fsk["energy"] = e_cost
		fsk["no_energy"] = e_cost > 0.0 and energy < e_cost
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


func is_dragon_fruit_equipped() -> bool:
	return current_fruit == DRAGON_ID


func is_stun_immune() -> bool:
	return is_dragon_east_form()


func add_fury(amount: float) -> void:
	if current_fruit != DRAGON_ID:
		return
	fury = clampf(fury + amount, 0.0, FURY_MAX)


func drain_fury(amount: float, silent: bool = false) -> void:
	if current_fruit != DRAGON_ID or dragon_form == FORM_BASE:
		return
	fury = maxf(0.0, fury - amount)
	if fury <= 0.0:
		_force_dragon_base(not silent)


## Урон, нанесённый игроком: заполняет Fury до оранжевой отметки и красную — только уроном.
func on_damage_dealt(amount: float, is_skill: bool = false) -> void:
	if current_fruit != DRAGON_ID or dead or amount <= 0.0:
		return
	if dragon_form == FORM_BASE:
		if fury < FURY_ORANGE:
			var gain: float = amount * (0.13 if is_skill else 0.055)
			if is_skill:
				gain += 0.9
			fury = minf(FURY_ORANGE, fury + gain)
		elif fury < FURY_MAX:
			var red_gain: float = amount * (0.07 if is_skill else 0.038)
			if is_skill:
				red_gain += 0.35
			fury = minf(FURY_MAX, fury + red_gain)
	else:
		# В трансформациях попадания частично возвращают израсходованную Fury.
		var restore: float = amount * (0.04 if dragon_form == FORM_HYBRID else 0.028)
		if is_skill:
			restore += 0.4
		fury = minf(FURY_MAX, fury + restore)


func _force_dragon_base(with_fx: bool = true) -> void:
	var was_transformed: bool = dragon_form != FORM_BASE
	dragon_form = FORM_BASE
	dragon_prev_form = FORM_BASE
	dragon_loop_timer = 0.0
	dragon_rise_timer = 0.0
	dragon_lift = 0.0
	dragon_soar_timer = 0.0
	dragon_soar_east = false
	attack_held = false
	_dragon_vis_active = false
	if current_fruit == DRAGON_ID and active_slot != SLOT_NONE and active_kind() != "fruit_eaten":
		active_slot = find_slot("fruit_eaten", DRAGON_ID)
		combo_index = 0
		combo_window = 0.0
		attack_lock = 0.0
	if with_fx and was_transformed and game != null:
		if game.fx != null:
			game.fx.spawn_ring(global_position, Color("#FF7A2E"), 96.0, 0.36)
			game.fx.spawn_burst(global_position, Color("#FFE066"), 7, 190.0)
		if game.hud != null:
			game.hud.toast("Fury иссякла — возврат к базовой форме")
	queue_redraw()


## Императивная эволюция V: возвращает новую форму (0 — база, 1 — гибрид, 2 — восток).
## Повторное нажатие возвращает предыдущую форму без дополнительной траты Fury Meter.
func perform_dragon_evolution(origin: Vector2, dir: Vector2) -> int:
	if current_fruit != DRAGON_ID:
		return FORM_BASE
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = facing
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	if dragon_form != FORM_BASE:
		# Из Hybrid при полной шкале V усиливает форму до East (запоминаем Hybrid как предыдущую).
		if dragon_form == FORM_HYBRID and fury >= FURY_MAX:
			return _enter_dragon_form(FORM_EAST, FORM_HYBRID, origin, d, true)
		var target: int = dragon_prev_form
		if target == FORM_EAST or target == dragon_form:
			target = FORM_BASE
		return _enter_dragon_form(target, dragon_form, origin, d, false)
	if fury >= FURY_MAX:
		return _enter_dragon_form(FORM_EAST, FORM_BASE, origin, d, true)
	if fury >= FURY_ORANGE:
		return _enter_dragon_form(FORM_HYBRID, FORM_BASE, origin, d, true)
	return FORM_BASE


func _enter_dragon_form(form: int, from_form: int, origin: Vector2, d: Vector2, spend_cost: bool) -> int:
	if spend_cost:
		if form == FORM_EAST:
			fury = maxf(0.0, fury - FURY_EAST_COST)
		elif form == FORM_HYBRID:
			fury = maxf(0.0, fury - FURY_HYBRID_COST)
	dragon_form = form
	dragon_prev_form = from_form if spend_cost else FORM_BASE
	dragon_loop_timer = 0.0
	dragon_rise_timer = 0.0
	dragon_lift = 0.0
	dragon_soar_timer = 0.0
	dragon_soar_east = false
	attack_held = false
	combo_index = 0
	combo_window = 0.0
	attack_lock = 0.0
	if form == FORM_EAST:
		active_slot = find_slot("fruit_eaten", DRAGON_ID)
		invuln_timer = maxf(invuln_timer, 0.5)
		_dragon_vis.reset_spine(global_position + d * 24.0, d, 1 if d.x >= 0.0 else -1)
		_dragon_vis_active = true
		if game != null and game.hud != null:
			game.hud.toast("Monarch's Scales: форма восточного дракона")
	elif form == FORM_HYBRID:
		invuln_timer = maxf(invuln_timer, 0.4)
		_dragon_vis_active = false
		if game != null and game.hud != null:
			if from_form == FORM_EAST:
				game.hud.toast("Возврат к гибридной форме")
			else:
				game.hud.toast("Draconic Blood: гибридная форма")
	else:
		_dragon_vis_active = false
		if active_slot != SLOT_NONE and active_kind() != "fruit_eaten":
			active_slot = find_slot("fruit_eaten", DRAGON_ID)
		invuln_timer = maxf(invuln_timer, 0.25)
		if game != null:
			if game.hud != null:
				game.hud.toast("Возврат к базовой форме")
	if game != null and game.fx != null:
		game.fx.spawn_ring(global_position, Color("#FFB04A"), 88.0 if form != FORM_EAST else 128.0, 0.34)
		game.fx.spawn_burst(global_position, Color("#FFE066"), 6, 170.0)
	queue_redraw()
	return form


## X (East) «огненный вихрь»: дракон раскручивается из центра по орбите вокруг
## origin (два оборота), одновременно поднимается вверх, затем резко и плавно
## пикирует в точку удара slam_pos. Движение — 72% орбита, 28% слам.
func start_dragon_loop(origin: Vector2, dir: Vector2, duration: float, slam_pos: Vector2 = Vector2.INF) -> void:
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = facing
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	dragon_loop_center = origin
	dragon_loop_start = origin
	dragon_loop_end = slam_pos if slam_pos != Vector2.INF else origin
	dragon_loop_orbit = 58.0
	dragon_loop_radius = dragon_loop_orbit
	dragon_loop_turns = 2.0
	dragon_loop_lift = 78.0
	dragon_loop_sign = 1.0 if d.x >= 0.0 else -1.0
	dragon_loop_angle = 0.0
	dragon_loop_exit = dragon_loop_center + Vector2(cos(dragon_loop_angle + dragon_loop_sign * TAU * dragon_loop_turns), sin(dragon_loop_angle + dragon_loop_sign * TAU * dragon_loop_turns)) * dragon_loop_orbit
	dragon_loop_time = 0.0
	dragon_loop_duration = maxf(0.2, duration)
	dragon_loop_timer = dragon_loop_duration
	dragon_soar_timer = 0.0
	dragon_soar_east = false
	dragon_rise_timer = 0.0
	dragon_lift = 0.0
	dragon_loop_prev = global_position
	dragon_loop_prev_lift = 0.0
	_soar_trail_timer = 0.0
	facing = d
	invuln_timer = maxf(invuln_timer, dragon_loop_timer + 0.1)


## C (East) «кипящий подъём»: дракон неторопливо кружит и поднимается вокруг
## origin, расширяя орбиту, затем сходится к центру и опускается. 82% — подъём,
## 18% — сведение в центр.
func start_dragon_rise(origin: Vector2, dir: Vector2, duration: float) -> void:
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = facing
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	dragon_rise_center = origin
	dragon_rise_duration = maxf(0.4, duration)
	dragon_rise_timer = dragon_rise_duration
	dragon_rise_time = 0.0
	dragon_rise_radius = 96.0
	dragon_rise_lift = 118.0
	dragon_rise_sign = 1.0 if d.x >= 0.0 else -1.0
	dragon_rise_angle = d.angle() + PI * 0.5 * dragon_rise_sign
	dragon_loop_timer = 0.0
	dragon_soar_timer = 0.0
	dragon_soar_east = false
	dragon_lift = 0.0
	dragon_rise_prev = global_position
	dragon_rise_prev_lift = 0.0
	_soar_trail_timer = 0.0
	facing = d
	invuln_timer = maxf(invuln_timer, dragon_rise_duration + 0.15)


func start_dragon_soar(start_pos: Vector2, end_pos: Vector2, duration: float, east: bool, dir: Vector2) -> void:
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = facing
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	dragon_soar_start = start_pos
	dragon_soar_end = end_pos
	dragon_soar_duration = maxf(0.08, duration)
	dragon_soar_timer = dragon_soar_duration
	dragon_soar_dir = d
	dragon_soar_east = east
	dragon_soar_prev = start_pos
	_soar_trail_timer = 0.0
	dragon_loop_timer = 0.0
	dragon_rise_timer = 0.0
	dragon_lift = 0.0
	facing = d
	invuln_timer = maxf(invuln_timer, dragon_soar_duration + 0.12)


## Точка пасти дракона для VFX/лучей: у East — фактическая позиция головы позвоночника.
func dragon_mouth_world() -> Vector2:
	if dragon_form == FORM_EAST and _dragon_vis_active and _dragon_vis.initialized:
		var f: Vector2 = facing
		if f.length() < 0.1:
			f = Vector2.RIGHT
		f = f.normalized()
		var head0: Vector2 = _dragon_vis.nodes[0]
		return head0 + f * 22.0 + Vector2(0.0, 2.0 - dragon_lift)
	return _dragon_head_base() + Vector2(0.0, -18.0)


func _dragon_head_base() -> Vector2:
	var f: Vector2 = facing
	if f.length() < 0.1:
		f = Vector2.RIGHT
	f = f.normalized()
	return global_position + f * 26.0


func _is_attack_held() -> bool:
	if attack_held:
		return true
	return Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_K)


func set_current_fruit(fruit_id: String) -> void:
	var prev_kind: String = active_kind()
	var prev_id: String = active_id()
	current_fruit = fruit_id
	eaten_fruit_id = fruit_id
	if fruit_id != "" and not fruit_mastery.has(fruit_id):
		fruit_mastery[fruit_id] = 0.0
	for i in range(skill_cd.size()):
		skill_cd[i] = 0.0
		skill_max_cd[i] = 1.0
	if fruit_id != DRAGON_ID:
		_force_dragon_base(false)
		fury = 0.0
		dragon_loop_timer = 0.0
		dragon_rise_timer = 0.0
		dragon_lift = 0.0
		dragon_soar_timer = 0.0
	elif dragon_form != FORM_BASE:
		_force_dragon_base(true)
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
		if not ke.pressed:
			if ke.keycode == KEY_Z and _z_key_pending:
				if not _z_key_fired and _z_key_time < 0.24 and not game.dialogue_open:
					use_skill(0)
				_z_key_pending = false
				_z_key_fired = false
				_z_key_time = 0.0
			return
		if ke.echo:
			return
		match ke.keycode:
			KEY_Q:
				if not game.dialogue_open:
					try_dash()
			KEY_SPACE:
				if not game.dialogue_open:
					try_jump()
			KEY_Z:
				if not game.dialogue_open:
					if active_kind() == "fruit_eaten" and current_fruit == DRAGON_ID and not dead:
						_z_key_pending = true
						_z_key_fired = false
						_z_key_time = 0.0
					else:
						use_skill(0)
			KEY_X:
				if not game.dialogue_open:
					use_skill(1)
			KEY_C:
				if not game.dialogue_open:
					use_skill(2)
			KEY_V:
				if not game.dialogue_open:
					use_skill(3)
			KEY_F:
				if not game.dialogue_open:
					if active_kind() == "fruit_eaten" and current_fruit == DRAGON_ID:
						use_skill(4)
					else:
						game.try_interact()
			KEY_E:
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
	if _fury_toast_cd > 0.0:
		_fury_toast_cd -= delta
	for i in range(skill_cd.size()):
		if skill_cd[i] > 0.0:
			skill_cd[i] = maxf(0.0, skill_cd[i] - delta)
	for i in range(2):
		if sword_skill_cd[i] > 0.0:
			sword_skill_cd[i] = maxf(0.0, sword_skill_cd[i] - delta)
	if current_fruit == DRAGON_ID and not dead:
		energy = minf(max_energy, energy + ENERGY_REGEN * delta)
		if dragon_form == FORM_BASE and game != null and game.game_started and not game.is_modal_open():
			if fury < FURY_ORANGE:
				fury = minf(FURY_ORANGE, fury + 1.05 * delta)
	if _z_key_pending:
		_z_key_time += delta
		if not _z_key_fired and _z_key_time >= 0.24 and game != null and not dead and not game.dialogue_open and not game.is_modal_open():
			_z_key_fired = true
			use_skill(0, Vector2.ZERO, Vector2.INF, true)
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
	var dragon_special: bool = false
	if dragon_soar_timer > 0.0:
		dragon_special = true
		_process_dragon_soar(delta)
	elif dragon_loop_timer > 0.0:
		dragon_special = true
		_process_dragon_loop(delta)
	elif dragon_rise_timer > 0.0:
		dragon_special = true
		_process_dragon_rise(delta)
	if not dragon_special:
		if dash_timer > 0.0:
			input_dir = dash_dir
		elif input_dir.length() > 0.08:
			facing = input_dir.normalized()
		var speed: float = 420.0 if is_dragon_east_form() else 260.0
		if dash_timer > 0.0:
			speed = 760.0
		elif flight_timer > 0.0:
			speed = 535.0
		if attack_lock > 0.0 and dash_timer <= 0.0:
			speed *= 0.62 if is_dragon_east_form() else 0.35
		velocity = input_dir * speed
		if velocity.length() > 0.1:
			if is_dragon_east_form():
				# Monarch's Scales: свободный полёт во все стороны без ограничений рельефа и воды.
				global_position += velocity * delta
			else:
				_try_move(delta)
		else:
			velocity = Vector2.ZERO
		if water_knockback > 0.0 and not is_dragon_east_form():
			water_knockback -= delta
			var safe: Vector2 = game.nearest_safe_point(global_position)
			global_position = global_position.move_toward(safe, 690.0 * delta)
			if global_position.distance_to(safe) < 10.0:
				global_position = safe
				water_knockback = 0.0
		if jump_height > 0.0 or jump_vel > 0.0:
			jump_height += jump_vel * delta
			jump_vel -= 760.0 * delta
			if jump_height <= 0.0:
				jump_height = 0.0
				jump_vel = 0.0
				air_jumps_left = max_air_jumps()
	else:
		water_knockback = 0.0
	# Удержание удара: в East — непрерывная струя пламени из пасти, в базе/гибриде — серия M1.
	if current_fruit == DRAGON_ID and active_kind() == "fruit_eaten" and not dead and dragon_soar_timer <= 0.0 and dragon_loop_timer <= 0.0 and dragon_rise_timer <= 0.0:
		if is_dragon_east_form():
			if _is_attack_held() and not game.is_modal_open() and not game.dialogue_open:
				game.dragon_jet_tick(self, delta)
				attack_anim = maxf(attack_anim, 0.2)
		elif _is_attack_held() and attack_lock <= 0.06:
			attack()
	_handle_water(delta)
	_update_dragon_visual(delta, input_dir)
	# Форсированная перерисовка только на боевых анимациях; ходьба — 20 Гц, покой — 10 Гц.
	var force_fx: bool = attack_anim > 0.0 or hit_flash > 0.0 or dash_timer > 0.0 or flight_timer > 0.0 or dragon_loop_timer > 0.0 or dragon_rise_timer > 0.0 or dragon_soar_timer > 0.0
	if is_dragon_east_form() and (velocity.length() > 0.1 or _is_attack_held()):
		force_fx = true
	var moving: bool = velocity.length() > 0.1 or jump_height > 0.0 or combo_window > 0.0 or dragon_loop_timer > 0.0 or dragon_rise_timer > 0.0 or dragon_soar_timer > 0.0 or (is_dragon_east_form() and _is_attack_held())
	_tick_visual(delta, force_fx, moving)


func _process_dragon_soar(delta: float) -> void:
	dragon_soar_timer -= delta
	var dur: float = maxf(0.02, dragon_soar_duration)
	var t: float = clampf(1.0 - dragon_soar_timer / dur, 0.0, 1.0)
	var e: float = t * t * (3.0 - 2.0 * t)
	var pos: Vector2 = dragon_soar_start.lerp(dragon_soar_end, e)
	var perp: Vector2 = Vector2(-dragon_soar_dir.y, dragon_soar_dir.x)
	if dragon_soar_east:
		pos += perp * (sin(t * PI * 2.2) * 38.0 * (1.0 - t * 0.30))
	# Ускорение вниз во время пикирования.
	if not dragon_soar_east:
		pos += Vector2(0.0, 92.0 * t * t)
	global_position = pos
	# Огненный шлейф вдоль волны полёта East (прогрессивно, а не заранее).
	if dragon_soar_east and game != null and game.fx != null:
		_soar_trail_timer -= delta
		if _soar_trail_timer <= 0.0:
			_soar_trail_timer = 0.04
			game.fx.spawn_dragon_jet(dragon_soar_prev + Vector2(0.0, 16.0), pos + Vector2(0.0, 16.0), 15.0, 0.24)
			if int(t * 20.0) % 3 == 0:
				game.fx.spawn_spark(pos + Vector2(0.0, 14.0), Color("#FFE066"), 3.2, 0.24)
	dragon_soar_prev = pos
	velocity = dragon_soar_dir * (560.0 if dragon_soar_east else 620.0)
	facing = dragon_soar_dir
	if dragon_soar_timer <= 0.0:
		dragon_soar_timer = 0.0
		global_position = dragon_soar_end
		var was_east: bool = dragon_soar_east
		var end_dir: Vector2 = dragon_soar_dir
		dragon_soar_east = false
		velocity = Vector2.ZERO
		if game != null:
			game.on_dragon_soar_end(self, dragon_soar_end, was_east, end_dir)


func _process_dragon_loop(delta: float) -> void:
	dragon_loop_timer -= delta
	dragon_loop_time += delta
	var dur: float = maxf(0.2, dragon_loop_duration)
	var tt: float = clampf(dragon_loop_time / dur, 0.0, 1.0)
	var loop_frac: float = 0.72
	var pos: Vector2 = global_position
	var lift: float = dragon_lift
	if dragon_loop_timer > 0.0 and tt < loop_frac:
		# Орбита-вихрь: радиус раскручивается из центра до orbit, два оборота, подъём.
		var lt: float = tt / loop_frac
		var grow: float = minf(1.0, lt / 0.26)
		var rad: float = dragon_loop_orbit * sin(grow * PI * 0.5)
		var ang: float = dragon_loop_angle + dragon_loop_sign * TAU * dragon_loop_turns * lt
		pos = dragon_loop_center + Vector2(cos(ang), sin(ang)) * rad
		lift = dragon_loop_lift * (1.0 - (1.0 - lt) * (1.0 - lt))
	elif tt >= loop_frac:
		# Последние 28%: ускоренный плавный слам вниз в точку удара.
		var st: float = clampf((tt - loop_frac) / maxf(0.05, 1.0 - loop_frac), 0.0, 1.0)
		var ee: float = st * st * (3.0 - 2.0 * st)
		var slam_e: float = st * st * (0.55 + 0.45 * st)
		pos = dragon_loop_exit.lerp(dragon_loop_end, slam_e)
		lift = dragon_loop_lift * (1.0 - ee)
	global_position = pos
	dragon_lift = lift
	var moved: Vector2 = pos - dragon_loop_prev
	if moved.length_squared() > 0.04:
		facing = moved.normalized()
	velocity = facing * 620.0
	if game != null and game.fx != null:
		_soar_trail_timer -= delta
		if _soar_trail_timer <= 0.0 and tt > 0.05:
			_soar_trail_timer = 0.045
			var cur_v: Vector2 = pos + Vector2(0.0, 12.0 - lift)
			var prev_v: Vector2 = dragon_loop_prev + Vector2(0.0, 12.0 - dragon_loop_prev_lift)
			if prev_v.distance_squared_to(cur_v) > 9.0:
				game.fx.spawn_dragon_jet(prev_v, cur_v, 13.0, 0.22)
			if int(tt * 26.0) % 4 == 0:
				game.fx.spawn_spark(cur_v, Color("#FFE066"), 3.0, 0.22)
	dragon_loop_prev = pos
	dragon_loop_prev_lift = lift
	if dragon_loop_timer <= 0.0:
		dragon_loop_timer = 0.0
		global_position = dragon_loop_end
		dragon_lift = 0.0
		velocity = Vector2.ZERO


func _process_dragon_rise(delta: float) -> void:
	dragon_rise_timer -= delta
	dragon_rise_time += delta
	var dur: float = maxf(0.4, dragon_rise_duration)
	var tt: float = clampf(dragon_rise_time / dur, 0.0, 1.0)
	var rise_frac: float = 0.82
	var pos: Vector2 = global_position
	var lift: float = dragon_lift
	if dragon_rise_timer > 0.0 and tt < rise_frac:
		var lt: float = tt / rise_frac
		var e: float = lt * lt * (3.0 - 2.0 * lt)
		var grow: float = 0.06 + 0.94 * e
		var rad: float = dragon_rise_radius * grow
		var ang: float = dragon_rise_angle + dragon_rise_sign * TAU * 1.35 * lt
		pos = dragon_rise_center + Vector2(cos(ang), sin(ang)) * rad
		lift = dragon_rise_lift * e
	elif tt >= rise_frac:
		var st: float = clampf((tt - rise_frac) / maxf(0.05, 1.0 - rise_frac), 0.0, 1.0)
		var ex: float = st * st * (3.0 - 2.0 * st)
		var end_ang: float = dragon_rise_angle + dragon_rise_sign * TAU * 1.35
		var orbit_end: Vector2 = dragon_rise_center + Vector2(cos(end_ang), sin(end_ang)) * dragon_rise_radius
		pos = orbit_end.lerp(dragon_rise_center, ex)
		lift = dragon_rise_lift * (1.0 - ex)
	global_position = pos
	dragon_lift = lift
	var moved: Vector2 = pos - dragon_rise_prev
	if moved.length_squared() > 0.04:
		facing = moved.normalized()
	velocity = facing * 360.0
	if game != null and game.fx != null:
		_soar_trail_timer -= delta
		if _soar_trail_timer <= 0.0:
			_soar_trail_timer = 0.05
			var cur_v2: Vector2 = pos + Vector2(0.0, 12.0 - lift)
			var prev_v2: Vector2 = dragon_rise_prev + Vector2(0.0, 12.0 - dragon_rise_prev_lift)
			if prev_v2.distance_squared_to(cur_v2) > 9.0:
				game.fx.spawn_dragon_jet(prev_v2, cur_v2, 14.0, 0.24)
			if int(tt * 40.0) % 3 == 0:
				game.fx.spawn_spark(cur_v2, Color("#FFE066"), 3.2, 0.28)
				game.fx.spawn_spark(cur_v2 + Vector2(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0)), Color("#C9A8FF"), 2.8, 0.30)
	dragon_rise_prev = pos
	dragon_rise_prev_lift = lift
	if dragon_rise_timer <= 0.0:
		dragon_rise_timer = 0.0
		global_position = dragon_rise_center
		dragon_lift = 0.0
		velocity = Vector2.ZERO


func _update_dragon_visual(delta: float, input_dir: Vector2) -> void:
	if current_fruit != DRAGON_ID or dragon_form != FORM_EAST or in_boat:
		_dragon_vis_active = false
		return
	var dir_v: Vector2 = facing
	if dragon_loop_timer > 0.0:
		dir_v = facing
	elif dragon_rise_timer > 0.0:
		dir_v = facing
	elif dragon_soar_timer > 0.0:
		dir_v = dragon_soar_dir
	elif input_dir.length() > 0.1:
		dir_v = input_dir.normalized()
	elif velocity.length() > 20.0:
		dir_v = velocity.normalized()
	if dir_v.length() < 0.05:
		dir_v = Vector2.RIGHT
	dir_v = dir_v.normalized()
	var head_world: Vector2 = global_position + dir_v * 24.0
	if not _dragon_vis_active or not _dragon_vis.initialized:
		_dragon_vis.reset_spine(head_world, dir_v, 1 if dir_v.x >= 0.0 else -1)
		_dragon_vis_active = true
	var moving_v: bool = velocity.length() > 20.0 or input_dir.length() > 0.1 or dragon_loop_timer > 0.0 or dragon_rise_timer > 0.0 or dragon_soar_timer > 0.0
	_dragon_vis.update(delta, head_world, dir_v, moving_v)


## Перерисовка игрока только при смене состояния/анимации: в покое 10 Гц, в движении 20 Гц.
func _tick_visual(delta: float, force: bool = false, moving: bool = false) -> void:
	# Боевые анимации (рывок/полёт/атака) — 30 Гц, ходьба/прыжок — 20 Гц, покой — 10 Гц.
	# Раньше force перерисовывал игрока каждый физический кадр (60 Гц) на рывке.
	_redraw_accum += delta
	var interval: float = 0.033 if force else (0.05 if moving else 0.1)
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
	if is_dragon_east_form() or dragon_soar_timer > 0.0 or dragon_loop_timer > 0.0 or dragon_rise_timer > 0.0:
		_water_in = false
		_water_probe = 0.08
		water_tick = 0.0
		return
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
	if slot_mode == "fruit_eaten" and current_fruit == DRAGON_ID:
		_dragon_attack(source_mode)
		return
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
	# Серийные удары не пишут сохранение на каждый взмах: мастерию сохранят
	# отложенный request_save (с убийств/навыков) или автосейв.


## M1 дракона: база — 4-ударное огненное комбо когтями, гибрид — 5 широких разрезов
## с поджогом, East — непрерывная струя пламени при удержании (тик из физики/каста).
func _dragon_attack(source_mode: String) -> void:
	if game == null or dragon_loop_timer > 0.0 or dragon_rise_timer > 0.0 or dragon_soar_timer > 0.0:
		return
	if dragon_form == FORM_EAST:
		attack_lock = 0.11
		attack_anim = maxf(0.18, attack_anim)
		attack_timer = attack_lock
		game.dragon_jet_tick(self, 0.16)
		return
	var hybrid: bool = dragon_form == FORM_HYBRID
	var combo_len: int = 5 if hybrid else 4
	var atk_range: float = 178.0 if hybrid else 138.0
	# Мягкая доводка на ближайшую цель в конусе удара: клики не «промахиваются» мимо визуала.
	var aim_best: Enemy = null
	var aim_best_d2: float = 1000000000.0
	var aim_reach: float = atk_range * 1.22
	var ei0: int = game.enemies.size() - 1
	while ei0 >= 0:
		var en: Enemy = game.enemies[ei0]
		ei0 -= 1
		if not is_instance_valid(en) or en.dead:
			continue
		var te0: Vector2 = en.global_position - global_position
		var d0: float = te0.length_squared()
		if d0 > (aim_reach + en.body_radius) * (aim_reach + en.body_radius):
			continue
		if d0 > 72.0 * 72.0 and facing.dot(te0.normalized()) < 0.30:
			continue
		if d0 < aim_best_d2:
			aim_best_d2 = d0
			aim_best = en
	if aim_best != null and is_instance_valid(aim_best):
		var td0: Vector2 = aim_best.global_position - global_position
		if td0.length_squared() > 0.01:
			facing = td0.normalized()
	if combo_window > 0.0:
		combo_index = (combo_index + 1) % combo_len
	else:
		combo_index = 0
	combo_window = 0.86
	var base_dmg: float = 14.0 + float(level) * 1.3 + float(int(stats.get("fruit", 1))) * 3.6 + get_fruit_mastery(current_fruit) * 0.12
	if aura_active:
		base_dmg *= 1.30
	var dmg_mult: float = 1.0
	var lock_time: float = 0.16
	var half_ang: float = 0.98 if hybrid else 0.82
	if hybrid:
		match combo_index:
			1:
				dmg_mult = 1.06
				lock_time = 0.17
			2:
				dmg_mult = 1.12
				lock_time = 0.18
			3:
				dmg_mult = 1.22
				atk_range *= 1.05
				lock_time = 0.20
			4:
				dmg_mult = 1.66
				atk_range *= 1.14
				half_ang = 1.15
				lock_time = 0.27
	else:
		match combo_index:
			1:
				dmg_mult = 1.08
				lock_time = 0.17
			2:
				dmg_mult = 1.22
				atk_range *= 1.06
				lock_time = 0.19
			3:
				dmg_mult = 1.62
				atk_range *= 1.16
				half_ang = 1.0
				lock_time = 0.25
	var final_hit: bool = combo_index == combo_len - 1
	var dmg: float = base_dmg * dmg_mult
	if game.fx != null:
		dmg *= game.fx.series_damage_mult()
		game.fx.register_series_hit()
	attack_lock = lock_time
	attack_anim = maxf(0.18, lock_time + 0.04)
	attack_timer = attack_lock
	var hit_any: bool = false
	var hit_pos: Vector2 = global_position + facing * atk_range * 0.62
	var got_hit_pos: bool = false
	var hit_origin: Vector2 = global_position + facing * 12.0
	var ei: int = game.enemies.size() - 1
	while ei >= 0:
		var enemy: Enemy = game.enemies[ei]
		ei -= 1
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		var to_e: Vector2 = enemy.global_position - hit_origin
		var reach: float = atk_range + enemy.body_radius
		if to_e.length_squared() <= reach * reach:
			if to_e.length_squared() < 54.0 * 54.0 or facing.dot(to_e.normalized()) > 0.02:
				var kb: Vector2 = to_e.normalized() * (190.0 if final_hit else 86.0)
				enemy.take_damage(dmg, "fire", kb, 0.0, 0.16 if final_hit else 0.0, source_mode, false, false)
				if hybrid:
					enemy.apply_burn(3.2, dmg * 0.16)
				hit_any = true
				if not got_hit_pos:
					hit_pos = enemy.global_position
					got_hit_pos = true
	if game.net != null:
		if game.net.hit_rivals_cone(global_position, facing, atk_range, half_ang, dmg, source_mode):
			hit_any = true
		game.net.hit_remote_players_cone(global_position, facing, atk_range, half_ang, dmg)
	if game.fx != null:
		var claw_col: Color = Color("#FF7A2E") if not hybrid else Color("#FF8A32")
		var vis_rad: float = atk_range * (0.92 if hybrid else 0.86)
		game.fx.spawn_dragon_claw(global_position + facing * atk_range * 0.46, facing.angle(), vis_rad, float(combo_index) + (5.0 if hybrid else 0.0), claw_col)
		if final_hit:
			game.fx.spawn_shockwave(hit_pos, Color("#FF7A2E"), atk_range * 1.05, 0.36)
			game.fx.spawn_ring(global_position + facing * 28.0, Color("#FFE066"), atk_range * 0.78, 0.28)
			game.fx.spawn_burst(global_position + facing * atk_range * 0.72, Color("#FFE066"), 6, 260.0, 4.2)
			game.shake_camera(0.06, 6.5)
		if hit_any:
			game.fx.spawn_burst(hit_pos, Color("#FF9438"), 5, 165.0, 3.8)
			game.fx.spawn_spark(hit_pos, Color("#FFE066"), 3.8, 0.30)
	if hybrid:
		drain_fury(1.5)


func use_skill(slot: int, aim_dir: Vector2 = Vector2.ZERO, aim_point: Vector2 = Vector2.INF, hold: bool = false) -> void:
	if in_boat or game == null or game.is_modal_open() or game.dialogue_open or not game.game_started or dead:
		return
	if slot < 0 or slot > 4:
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
	var fdata: Dictionary = FruitData.fruit(current_fruit)
	if fdata.is_empty():
		return
	var skills: Array = fdata["skills"] as Array
	if slot >= skills.size():
		return
	var sk: Dictionary = skills[slot] as Dictionary
	var kind: String = String(sk.get("kind", ""))
	var mastery: float = get_fruit_mastery(current_fruit)
	var threshold: float = FruitData.mastery_threshold(slot, current_fruit)
	if mastery < threshold:
		game.hud.toast("Навык откроется на мастерстве %.0f (сейчас %.0f)" % [threshold, mastery])
		return
	if skill_cd[slot] > 0.0:
		game.hud.toast("Навык перезаряжается: %.1f с" % skill_cd[slot])
		return
	var e_cost: float = float(sk.get("energy", 0.0))
	if e_cost > 0.0 and energy < e_cost:
		game.hud.toast("Недостаточно энергии: нужно %.0f" % e_cost)
		return
	if current_fruit == DRAGON_ID and kind == "dragon_evolution" and dragon_form == FORM_BASE and fury < FURY_ORANGE:
		if _fury_toast_cd <= 0.0:
			_fury_toast_cd = 0.6
			game.hud.toast("Fury ещё не полон: заполните оранжевую шкалу")
		return
	var aim: Dictionary = FruitData.aim_info(kind)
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
	if e_cost > 0.0:
		energy = maxf(0.0, energy - e_cost)
	var cd: float = float(sk.get("cooldown", 3.0))
	skill_cd[slot] = cd
	skill_max_cd[slot] = cd
	var before_mastery: float = mastery
	add_fruit_mastery(current_fruit, 1.5)
	# Трансформированные формы тратят Fury на навыки; при нуле откат в базу до каста.
	if current_fruit == DRAGON_ID and dragon_form != FORM_BASE and kind != "dragon_evolution":
		var drain_amt: float = 2.2 + e_cost * 0.07
		if kind == "dragon_heatwave":
			drain_amt += 1.2
		drain_fury(drain_amt)
	game.cast_fruit_skill(current_fruit, slot, global_position, dir, self, point, hold)
	var unlock_n: int = 5 if current_fruit == DRAGON_ID else 3
	for check_slot in range(mini(skills.size(), unlock_n)):
		var th: float = FruitData.mastery_threshold(check_slot, current_fruit)
		if before_mastery < th and get_fruit_mastery(current_fruit) >= th:
			var unlocked_name: String = String(((skills[check_slot] as Dictionary).get("name", "Навык")))
			game.hud.toast("Открыт навык: %s" % unlocked_name)
	game.request_save()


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
	game.request_save()


func start_flight(duration: float) -> void:
	flight_timer = maxf(flight_timer, duration)
	if game != null:
		game.hud.toast("Полёт света!")
		game.fx.spawn_ring(global_position, Color("#FFE680"), 110.0, 0.4)
		game.fx.spawn_burst(global_position, Color("#FFE680"), 14, 220.0)


func take_damage(amount: float, source_pos: Vector2 = Vector2.ZERO, ignore_invuln: bool = false, from_npc: bool = false) -> void:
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
	var dmg: float = amount * reduction
	if current_fruit == DRAGON_ID:
		if dragon_form == FORM_EAST:
			# Monarch's Scales: +60% сопротивления урону.
			dmg *= 0.40
		elif dragon_form == FORM_HYBRID:
			# Draconic Blood: +20% сопротивления, +34% против NPC.
			dmg *= 0.66 if from_npc else 0.80
	dmg = maxf(1.0, dmg)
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
	# Получение урона в трансформации сжигает Fury (в East — медленнее).
	if current_fruit == DRAGON_ID and dragon_form != FORM_BASE:
		drain_fury(7.5 if dragon_form == FORM_HYBRID else 5.5)
	if hp <= 0.0:
		_die()


func _die() -> void:
	if dead:
		return
	dead = true
	if current_fruit == DRAGON_ID:
		_force_dragon_base(false)
		fury = 0.0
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
		game.request_save()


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
		"hp": hp,
		"fury": fury,
		"energy": energy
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
	skill_cd = [0.0, 0.0, 0.0, 0.0, 0.0]
	skill_max_cd = [1.0, 1.0, 1.0, 1.0, 1.0]
	sword_skill_cd = [0.0, 0.0]
	sword_skill_max_cd = [1.0, 1.0]
	dragon_form = FORM_BASE
	dragon_prev_form = FORM_BASE
	dragon_loop_timer = 0.0
	dragon_rise_timer = 0.0
	dragon_lift = 0.0
	dragon_soar_timer = 0.0
	dragon_soar_east = false
	attack_held = false
	_dragon_vis_active = false
	energy = clampf(float(data.get("energy", ENERGY_MAX)), 0.0, ENERGY_MAX)
	if current_fruit == DRAGON_ID:
		fury = clampf(float(data.get("fury", 0.0)), 0.0, FURY_MAX)
	else:
		fury = 0.0


## Овал одним полигоном из общей таблицы (без аллокаций и без 9 кругов).
func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	ChubrikVisuals._ellipse(self, center, rx, ry, color)


func _poly3(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	_poly_buf[0] = a
	_poly_buf[1] = b
	_poly_buf[2] = c
	draw_colored_polygon(_poly_buf, color)


func _draw() -> void:
	if in_boat:
		return
	if is_dragon_east_form():
		# Восточный дракон: длинное 2D-тело-змей, предвыделенные буферы без аллокаций.
		# В X-вихре и C-подъёме тело поднято над землёй (dragon_lift), тень сжимается.
		var lf: float = clampf(dragon_lift / 160.0, 0.0, 1.0)
		draw_circle(Vector2(0.0, 34.0), 56.0 * (1.0 - 0.48 * lf), Color(0.0, 0.0, 0.0, 0.20 * (1.0 - 0.55 * lf)))
		_dragon_vis.draw_east(self, -global_position - Vector2(0.0, dragon_lift), bob_time)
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
		draw_arc(Vector2(0.0, body_y), 36.0, 0.0, TAU, 16, Color("#FFE680"), 3.0, false)
		_poly3(Vector2(-8, body_y - 2), Vector2(-48, body_y - 22), Vector2(-26, body_y + 3), Color("#FFF2B8"))
		_poly3(Vector2(8, body_y - 2), Vector2(48, body_y - 22), Vector2(26, body_y + 3), Color("#FFF2B8"))
	if aura_active and bool(techniques.get("aura", false)):
		var aura_col: Color = Color("#7D51D6")
		aura_col.a = 0.28 + 0.08 * sin(bob_time * 4.0)
		draw_circle(Vector2(0.0, body_y), 34.0, aura_col)
		draw_arc(Vector2(0.0, body_y), 40.0, 0.0, TAU, 16, Color(0.12, 0.08, 0.20, 0.55), 5.0, false)
	# Чубрик: тело рисуется всегда, руки — только в слоте [1] «Борьба».
	var mode: String = active_kind()
	var atk_total: float = 0.30 if (mode == "fruit_eaten" and current_fruit == "ice") else (0.32 if mode == "sword" else 0.27)
	var hybrid_vis: bool = current_fruit == DRAGON_ID and dragon_form == FORM_HYBRID
	var sc_vis: float = 1.24 if hybrid_vis else 1.0
	var base: Vector2 = Vector2(0.0, body_y + 18.0)
	var fwd: Vector2 = facing if facing.length() > 0.1 else Vector2.RIGHT
	fwd = fwd.normalized()
	if hybrid_vis:
		_dragon_vis.draw_hybrid_wings(self, base, fwd, bob_time, 0.92, 1.0)
	ChubrikVisuals.draw_chubrik(self, base, sc_vis, selected_hero, facing, bob_time, mode, combo_index, attack_anim, atk_total, hit_flash)
	if hybrid_vis:
		_dragon_vis.draw_hybrid_horns(self, base, fwd, bob_time, sc_vis, 0.96)
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var hand_r: Vector2 = Vector2(19.0 * sc_vis, body_y + 2.0 * sc_vis)
	var hand_l: Vector2 = Vector2(-19.0 * sc_vis, body_y + 2.0 * sc_vis)
	if mode == "sword" and equipped_sword != "":
		var sdata: Dictionary = SwordData.sword(equipped_sword)
		var scol: Color = sdata.get("color", Color("#E8F4FF")) as Color
		match equipped_sword:
			"iron_mace":
				var m_len: float = 52.0 + float(weapon_level) * 1.5
				draw_line(hand_r, hand_r + fwd * m_len, Color("#8C7A66"), 5.0, false)
				draw_circle(hand_r + fwd * m_len + side * 2.0, 10.5, scol)
				draw_circle(hand_r + fwd * m_len - fwd * 2.0, 6.0, scol.lightened(0.25))
			"pipe":
				var p_len: float = 66.0 + float(weapon_level) * 1.5
				draw_line(hand_r, hand_r + fwd * p_len, scol, 8.0, false)
				draw_line(hand_r - side * 5.0, hand_r + side * 5.0, scol.darkened(0.25), 6.0, false)
				draw_circle(hand_r + fwd * p_len, 6.5, scol.lightened(0.35))
			"bo_staff":
				var b_len: float = 74.0 + float(weapon_level) * 1.5
				draw_line(hand_r - fwd * 24.0, hand_r + fwd * b_len, Color("#C9A86A"), 4.3, false)
				draw_line(hand_r + fwd * b_len, hand_r + fwd * (b_len + 10.0), scol, 3.0, false)
				draw_circle(hand_r + fwd * (b_len + 12.0), 4.5, scol.lightened(0.3))
				draw_circle(hand_r - fwd * 24.0, 3.8, Color("#FFE680"))
			"trident":
				_draw_trident(hand_r, fwd, side, 58.0 + float(weapon_level) * 1.5, Color("#7CE8FF"), Color("#E6FBFF"))
			"twin_blades":
				var t_len: float = 36.0 + float(weapon_level) * 1.2
				draw_line(hand_r, hand_r + fwd * t_len + side * 5.0, scol, 3.6, false)
				draw_line(hand_l, hand_l + fwd * t_len - side * 5.0, scol.lightened(0.15), 3.6, false)
			"triple_katana":
				var k_len: float = 48.0 + float(weapon_level) * 1.4
				draw_line(hand_r, hand_r + fwd * k_len + side * 7.0, scol, 3.2, false)
				draw_line(hand_r, hand_r + fwd * (k_len + 4.0), scol.lightened(0.2), 3.4, false)
				draw_line(hand_r, hand_r + fwd * k_len - side * 7.0, scol.darkened(0.12), 3.2, false)
			"cutlass":
				var c_len: float = 46.0 + float(weapon_level) * 1.5
				var c_mid: Vector2 = hand_r + fwd * (c_len * 0.55)
				var c_tip: Vector2 = hand_r + fwd * c_len + side * 10.0
				draw_line(hand_r, c_mid, scol, 5.0, false)
				draw_line(c_mid, c_tip, scol.lightened(0.2), 4.2, false)
				draw_arc(hand_r + fwd * 2.0, 7.0, fwd.angle() + PI * 0.5, fwd.angle() + PI * 1.35, 10, Color("#F2B84B"), 2.4, false)
			"spirit_blade":
				var sp_len: float = 54.0 + float(weapon_level) * 2.0
				var sp_glow: Color = scol
				sp_glow.a = 0.32
				draw_line(hand_r, hand_r + fwd * sp_len + side * 6.0, sp_glow, 14.0, false)
				draw_line(hand_r, hand_r + fwd * sp_len + side * 6.0, scol, 4.8, false)
				draw_circle(hand_r, 5.0, Color("#FFE680"))
			_:
				var s_len: float = 46.0 + float(weapon_level) * 2.0
				draw_line(hand_r, hand_r + fwd * s_len + side * 6.0, scol, 4.4, false)
				draw_line(hand_r, hand_r + fwd * s_len + side * 8.0, scol.lightened(0.4), 1.6, false)
				draw_line(hand_r - side * 5.0, hand_r + side * 5.0, Color("#F2B84B"), 2.5, false)
	elif mode == "fruit_eaten" and current_fruit == "ice":
		_draw_trident(hand_r, fwd, side, 50.0 + float(weapon_level) * 1.5, Color("#7CE8FF"), Color("#E6FBFF"))
	elif mode == "fruit_eaten" and current_fruit != "":
		FruitVisuals.draw_fruit_icon(self, current_fruit, Vector2(-21.0, body_y + 2.0), 34.0, bob_time)
	# Руки чубрика рисует ChubrikVisuals: ровно две (левая и правая) только на слоте «Борьба»,
	# на слотах меча и плода руки полностью скрыты. Процедурные руки здесь не дублируются.
	# Визуал удара: без следов клинка в «Борьбе» (там работают сферы давления VFX).
	if attack_anim > 0.0 and (mode == "sword" or mode == "fruit_eaten") and not (mode == "fruit_eaten" and current_fruit == DRAGON_ID):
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
		draw_arc(Vector2(0.0, body_y), radius, facing.angle() - 1.1, facing.angle() + 1.1, 14, col, 7.0, false)
func _draw_trident(hand: Vector2, fwd: Vector2, side: Vector2, shaft_len: float, col_a: Color, col_b: Color) -> void:
	# Древко и трёхзубая кристальная головка.
	var glow: Color = col_a
	glow.a = 0.26
	draw_line(hand - fwd * 18.0, hand + fwd * shaft_len, glow, 9.0, false)
	draw_line(hand - fwd * 18.0, hand + fwd * shaft_len, col_a, 3.6, false)
	var head: Vector2 = hand + fwd * shaft_len
	draw_line(head - side * 10.0, head + fwd * 16.0 - side * 10.0, col_a, 3.4, false)
	draw_line(head + side * 10.0, head + fwd * 16.0 + side * 10.0, col_a, 3.4, false)
	draw_line(head, head + fwd * 24.0, col_b, 4.2, false)
	# Кристальные наконечники (общий буфер без аллокаций в _draw).
	_poly3(head + fwd * 34.0, head + fwd * 20.0 - side * 5.0, head + fwd * 20.0 + side * 5.0, col_b)
	_poly3(head + fwd * 25.0 - side * 10.0, head + fwd * 12.0 - side * 14.0, head + fwd * 12.0 - side * 6.0, col_a)
	_poly3(head + fwd * 25.0 + side * 10.0, head + fwd * 12.0 + side * 14.0, head + fwd * 12.0 + side * 6.0, col_a)
	draw_circle(head, 4.0, col_b)
