class_name SkySeaMain
extends Node2D

## SkySea — единый бесшовный океан Первого моря: мир, бой, лодки, NPC, сохранение.

const SAVE_PATH := "user://save.json"
const AUTOSAVE_INTERVAL := 20.0
const ENEMY_NEAR_DIST := 1100.0
const ENEMY_ACTIVE_DIST := 2000.0
const ENEMY_LOD_INTERVAL := 0.25
const KILL_RESPAWN_DELAY := 25.0
const CAMERA_OFFSET := Vector2(0.0, -26.0)
const SPAWN_CLEAR_DIST := 260.0
const HINT_UPDATE_INTERVAL := 0.1

@onready var ocean_view: OceanView = $OceanLayer/Ocean
@onready var camera: Camera2D = $Camera2D
@onready var world_layer: Node2D = $World
@onready var entities: Node2D = $Entities
@onready var fx: VfxManager = $Fx
@onready var hud: GameHud = $HudLayer/Hud

var player: Player
var enemies: Array[Enemy] = []
var npcs: Array[Npc] = []
var boats: Array[Boat] = []
var island_views: Array[IslandView] = []
var compass_island_id: String = ""
var _compass_level: int = 1
var pickups: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var frozen_patches: Array[Dictionary] = []
var respawn_queue: Array[Dictionary] = []
var boat_spots: Dictionary = {}
var islands_list: Array[Dictionary] = []
var active_quest_id: String = ""
var active_quest_island: String = ""
var active_quest_offer: Dictionary = {}
var quest_progress: int = 0
var quest_target: int = 0
var completed_quests: Array[String] = []
var game_started: bool = false
var shake_timer: float = 0.0
var shake_strength: float = 0.0
var shake_duration: float = 0.08
var interaction_hint: String = ""
var world_time: float = 0.0
var autosave_timer: float = AUTOSAVE_INTERVAL
var redraw_timer: float = 0.0
var activation_timer: float = 0.0
var hint_timer: float = 0.0
var respawn_seq: int = 0
var kills_since_save: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	islands_list = WorldData.islands()
	if fx != null:
		fx.setup(self)
	var pscene: PackedScene = load("res://scenes/player.tscn") as PackedScene
	if pscene != null:
		player = pscene.instantiate() as Player
	if player == null:
		player = Player.new()
	player.game = self
	entities.add_child(player)
	var saved: Dictionary = _load_save()
	if not saved.is_empty():
		player.apply_save_dict(saved)
		_restore_extra(saved)
	else:
		player.coins = 300
	_build_island_views()
	_spawn_world()
	_place_player_after_load()
	game_started = player.faction != ""
	_compass_level = player.level
	_refresh_compass_target(false)
	if hud != null:
		hud.bind_game(self)
		if not game_started:
			hud.open_modal("faction")
	if camera != null:
		camera.global_position = player.global_position + CAMERA_OFFSET
		camera.reset_smoothing()
	_update_enemy_activation()


func _build_island_views() -> void:
	island_views.clear()
	var parent: Node = world_layer if world_layer != null else self
	for island in islands_list:
		var iv: IslandView = IslandView.new()
		parent.add_child(iv)
		iv.setup(island)
		island_views.append(iv)


# ---------------------------------------------------------------------------
# Сохранение и загрузка
# ---------------------------------------------------------------------------

func _load_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _restore_extra(data: Dictionary) -> void:
	completed_quests = []
	var cq: Variant = data.get("completed_quests", [])
	if cq is Array:
		for item in (cq as Array):
			completed_quests.append(String(item))
	active_quest_id = String(data.get("active_quest_id", ""))
	active_quest_island = String(data.get("active_quest_island", ""))
	active_quest_offer = {}
	var ao: Variant = data.get("active_quest_offer", {})
	if ao is Dictionary:
		active_quest_offer = (ao as Dictionary).duplicate(true)
	quest_progress = maxi(0, int(data.get("quest_progress", 0)))
	quest_target = maxi(0, int(data.get("quest_target", 0)))
	if active_quest_island != "" and active_quest_id != "":
		var off: Dictionary = quest_offer_by_id(active_quest_island, active_quest_id)
		if off.is_empty():
			active_quest_id = ""
			active_quest_island = ""
			active_quest_offer = {}
			quest_progress = 0
			quest_target = 0
		elif player != null:
			active_quest_offer = off
			quest_target = maxi(1, int(off.get("count", 1)))
			player.active_quest = active_quest_island


func save_game() -> void:
	if player == null:
		return
	var data: Dictionary = player.to_save_dict()
	data["active_quest_id"] = active_quest_id
	data["active_quest_island"] = active_quest_island
	data["active_quest_offer"] = active_quest_offer.duplicate(true)
	data["quest_progress"] = quest_progress
	data["quest_target"] = quest_target
	data["completed_quests"] = Array(completed_quests)
	data["saved_at"] = Time.get_unix_time_from_system()
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	kills_since_save = 0


func choose_hero(hero_id: String) -> void:
	if player == null:
		return
	var norm: String = Player.normalize_hero(hero_id)
	var was_started: bool = game_started
	var changed: bool = player.selected_hero != norm or player.faction == ""
	player.set_selected_hero(norm)
	game_started = true
	if was_started and changed:
		_respawn_world_enemies()
	else:
		_remove_aligned_enemies()
	if hud != null:
		hud.close_modal()
		hud.toast("Героиня: %s. Комната выбрана!" % Player.hero_display_name(norm))
	if fx != null:
		fx.spawn_ring(player.global_position, player.hero_accent_color(), 150.0, 0.6)
		fx.spawn_burst(player.global_position, player.hero_trail_color(), 24, 260.0)
		fx.spawn_afterimage_pair(player.global_position, player.facing, player.hero_trail_color(), 34.0)
	save_game()


func switch_hero(hero_id: String) -> void:
	choose_hero(hero_id)


func choose_faction(faction_name: String) -> void:
	if faction_name == "Дозорный":
		choose_hero("akari")
	elif faction_name == "Пират":
		choose_hero("izumi")


func _respawn_world_enemies() -> void:
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		enemies.remove_at(i)
		if is_instance_valid(e):
			e.queue_free()
		i -= 1
	respawn_queue.clear()
	for island in islands_list:
		_spawn_island_enemies(island)
	_update_enemy_activation()


# ---------------------------------------------------------------------------
# Спавн мира
# ---------------------------------------------------------------------------

func _place_player_after_load() -> void:
	var spawn_island: Dictionary = WorldData.island_by_id("start")
	var spawn_pos: Vector2 = Vector2(-10400.0, 5600.0)
	if not spawn_island.is_empty():
		var sd: Vector2 = WorldData.dock_direction(spawn_island)
		var sr: float = float(spawn_island.get("radius", 1800.0))
		spawn_pos = _landing_point(spawn_island, sd * (sr * 0.80 - 110.0))
	if player.home_island_id != "" and _is_solid_ground(player.home_point):
		spawn_pos = player.home_point
		var home_isl: Dictionary = WorldData.island_by_id(player.home_island_id)
		if not home_isl.is_empty():
			spawn_island = home_isl
	player.global_position = spawn_pos
	if not spawn_island.is_empty():
		var sid: String = String(spawn_island.get("id", "start"))
		spawn_boat(sid, player.active_boat_type, true)


func _spawn_world() -> void:
	for island in islands_list:
		var center: Vector2 = island["pos"] as Vector2
		var npc_data: Array = island.get("npcs", []) as Array
		for nd in npc_data:
			var data: Dictionary = nd as Dictionary
			var local: Vector2 = data.get("pos", Vector2.ZERO) as Vector2
			var npc: Npc = _make_npc(data, island, _landing_point(island, local))
			if npc != null:
				npcs.append(npc)
		_spawn_island_enemies(island)


func _make_npc(data: Dictionary, island: Dictionary, world_pos: Vector2) -> Npc:
	var nscene: PackedScene = load("res://scenes/npc.tscn") as PackedScene
	var npc: Npc = null
	if nscene != null:
		npc = nscene.instantiate() as Npc
	if npc == null:
		npc = Npc.new()
	entities.add_child(npc)
	npc.setup(self, data, island)
	npc.global_position = world_pos
	return npc


func _spawn_island_enemies(island: Dictionary) -> void:
	var reg: Array = island.get("enemies", []) as Array
	for ed in reg:
		var data: Dictionary = ed as Dictionary
		var count: int = int(data.get("count", 1))
		for i in range(count):
			_spawn_enemy(island, data, i, false)
	var bosses: Array = island.get("bosses", []) as Array
	for bd in bosses:
		var bdata: Dictionary = bd as Dictionary
		var bcount: int = int(bdata.get("count", 1))
		for i in range(bcount):
			_spawn_enemy(island, bdata, i, true)


func _spawn_enemy(island: Dictionary, data: Dictionary, index: int, boss: bool) -> Enemy:
	var kind: String = String(data.get("kind", "enemy"))
	if player != null and WorldData.kind_aligned(kind, player.faction):
		return null
	var es: PackedScene = load("res://scenes/enemy.tscn") as PackedScene
	var e: Enemy = null
	if es != null:
		e = es.instantiate() as Enemy
	if e == null:
		e = Enemy.new()
	entities.add_child(e)
	var edata: Dictionary = data.duplicate(true)
	edata["boss"] = boss
	edata["slot_index"] = index
	var local: Vector2 = _enemy_local_pos(island, kind, index, boss)
	local = _resolve_enemy_spawn(island, local)
	var center: Vector2 = island["pos"] as Vector2
	e.setup(self, edata, island, center + local)
	enemies.append(e)
	return e


## Гарантирует, что враг стоит на суше и вне мирных зон (сдвиг к центру острова при необходимости).
func _resolve_enemy_spawn(island: Dictionary, local: Vector2) -> Vector2:
	var center: Vector2 = island["pos"] as Vector2
	if _is_solid_ground(center + local) and not is_peaceful_local(island, local):
		return local
	var inward: Vector2 = (-local.normalized()) if local.length() > 1.0 else Vector2.ZERO
	var side: Vector2 = Vector2(-inward.y, inward.x)
	for step in range(1, 11):
		var s: float = float(step) * 45.0
		for off in [inward * s, side * s, -side * s]:
			var cand: Vector2 = local + (off as Vector2)
			var cp: Vector2 = center + cand
			if _is_solid_ground(cp) and not is_peaceful_local(island, cand):
				return cand
	var lp: Vector2 = _landing_point(island, local)
	return lp - center


func _remove_aligned_enemies() -> void:
	if player == null:
		return
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		if not is_instance_valid(e) or WorldData.kind_aligned(e.kind, player.faction):
			enemies.remove_at(i)
			if is_instance_valid(e):
				e.queue_free()
		i -= 1


func _quest_npc_positions(island_id: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for npc in npcs:
		if not is_instance_valid(npc) or npc.island_id != island_id:
			continue
		if npc.role == "quest":
			out.append(npc.global_position)
	if out.is_empty():
		for npc in npcs:
			if is_instance_valid(npc) and npc.island_id == island_id:
				out.append(npc.global_position)
	return out


func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _spawn_point_valid(island: Dictionary, wp: Vector2, island_id: String) -> bool:
	var center: Vector2 = island["pos"] as Vector2
	var radius: float = float(island.get("radius", 450.0))
	var local_len: float = wp.distance_to(center)
	# Боевая зона острова: суша в средней части, без причальной стороны.
	if local_len < radius * 0.16 or local_len > radius * 0.72:
		return false
	if (wp - center).normalized().dot(WorldData.dock_direction(island)) > 0.80:
		return false
	if _npc_min_dist(wp) < 105.0:
		return false
	if is_peaceful_local(island, wp - center):
		return false
	if player != null and wp.distance_to(player.global_position) < SPAWN_CLEAR_DIST:
		return false
	if _dist_point_segment(wp, WorldData.dock_start(island), WorldData.dock_end(island)) < SPAWN_CLEAR_DIST:
		return false
	for qp in _quest_npc_positions(island_id):
		if wp.distance_to(qp) < SPAWN_CLEAR_DIST:
			return false
	return true


func _enemy_local_pos(island: Dictionary, kind: String, index: int, boss: bool) -> Vector2:
	return WorldData.enemy_local_pos(island, kind, index, boss)


func _npc_min_dist(pos: Vector2) -> float:
	var best: float = 99999.0
	for npc in npcs:
		if not is_instance_valid(npc):
			continue
		var d: float = npc.global_position.distance_to(pos)
		if d < best:
			best = d
	return best


# ---------------------------------------------------------------------------
# Геометрия мира, суша, причалы, препятствия
# ---------------------------------------------------------------------------

func _coast_radius(island: Dictionary, angle: float) -> float:
	var s: float = float(island.get("seed", 1.0))
	var r: float = float(island.get("radius", 450.0))
	var wob: float = 1.0 + 0.055 * sin(angle * 3.0 + s) + 0.04 * sin(angle * 5.0 - s * 1.7) + 0.022 * sin(angle * 9.0 + s * 0.7)
	return r * wob


func _in_coast(pos: Vector2, island: Dictionary) -> bool:
	var c: Vector2 = island["pos"] as Vector2
	var r: float = float(island.get("radius", 450.0))
	var d: Vector2 = pos - c
	if absf(d.x) > r * 1.2 or absf(d.y) > r * 1.2:
		return false
	var dist: float = d.length()
	if dist > r * 1.2:
		return false
	if dist < 1.0:
		return true
	return dist <= _coast_radius(island, d.angle())


func _prop_radius(kind: String) -> float:
	return WorldData.prop_radius(kind)


func _blocked_in_island(local: Vector2, island: Dictionary) -> bool:
	return WorldData.blocked_local(local, island)


## Мирная зона острова в локальных координатах: причал с торговцем лодок, хаб, гача.
func is_peaceful_local(island: Dictionary, local: Vector2) -> bool:
	var zones: Array = island.get("safe_zones", []) as Array
	for zd in zones:
		var z: Dictionary = zd as Dictionary
		if local.distance_to(z.get("pos", Vector2.ZERO) as Vector2) <= float(z.get("radius", 0.0)):
			return true
	return false


## Мирная зона любого острова в мировых координатах (для сброса агрессии врагов).
func is_peaceful_world(wp: Vector2) -> bool:
	for island in islands_list:
		var c: Vector2 = island["pos"] as Vector2
		var rad: float = float(island.get("radius", 1800.0))
		var lim: float = rad * 1.5 + 520.0
		if wp.distance_squared_to(c) > lim * lim:
			continue
		if is_peaceful_local(island, wp - c):
			return true
	return false


func _is_solid_ground(pos: Vector2) -> bool:
	for island in islands_list:
		if _in_coast(pos, island):
			return not _blocked_in_island(pos - (island["pos"] as Vector2), island)
	return false


func _on_dock(pos: Vector2, island: Dictionary) -> bool:
	var dir: Vector2 = WorldData.dock_direction(island)
	var start: Vector2 = WorldData.dock_start(island) - dir * 14.0
	var end: Vector2 = WorldData.dock_end(island)
	var rel: Vector2 = pos - start
	var total: float = start.distance_to(end)
	var along: float = rel.dot(dir)
	if along < -6.0 or along > total + 8.0:
		return false
	var perp: float = absf(rel.dot(Vector2(-dir.y, dir.x)))
	return perp <= 30.0


func is_on_land(pos: Vector2) -> bool:
	for island in islands_list:
		if _in_coast(pos, island):
			return not _blocked_in_island(pos - (island["pos"] as Vector2), island)
	var pr2: float = 30.0 * 30.0
	for island in islands_list:
		var c: Vector2 = island["pos"] as Vector2
		var r: float = float(island.get("radius", 450.0)) + 210.0
		if pos.distance_squared_to(c) > r * r:
			continue
		if _on_dock(pos, island):
			return true
	for patch in frozen_patches:
		var pp: Vector2 = patch["pos"] as Vector2
		var rad: float = float(patch["radius"])
		if pp.distance_squared_to(pos) <= rad * rad:
			return true
	return false


func is_modal_open() -> bool:
	return hud != null and hud.is_modal_open()


func can_player_enter(pos: Vector2) -> bool:
	if is_on_land(pos):
		return true
	if player == null:
		return false
	if player.is_flying():
		return true
	if player.has_fruit() and not player.in_boat:
		return true
	return false


func _landing_point(island: Dictionary, local: Vector2) -> Vector2:
	var c: Vector2 = island["pos"] as Vector2
	var wp: Vector2 = c + local
	if _is_solid_ground(wp):
		return wp
	for off in [26.0, 52.0, 84.0, 120.0, 160.0, 210.0]:
		var orr: float = float(off)
		for k in range(12):
			var ang: float = TAU * float(k) / 12.0 + orr * 0.05
			var cand: Vector2 = wp + Vector2(cos(ang), sin(ang)) * orr
			if _is_solid_ground(cand):
				return cand
	var r: float = float(island.get("radius", 450.0))
	for frac in [0.6, 0.48, 0.36, 0.24, 0.12]:
		var fr: float = float(frac)
		for k in range(16):
			var ang2: float = TAU * float(k) / 16.0 + fr * 3.0
			var cand2: Vector2 = c + Vector2(cos(ang2), sin(ang2)) * r * fr
			if _is_solid_ground(cand2):
				return cand2
	return c


func _find_safe_point(pos: Vector2, max_radius: float, allow_boats: bool = true) -> Vector2:
	if is_on_land(pos):
		return pos
	if allow_boats and player != null and not player.in_boat:
		for boat in boats:
			if not is_instance_valid(boat):
				continue
			if boat.global_position.distance_to(pos) <= 270.0:
				return boat.global_position
	var r: float = 36.0
	while r <= max_radius:
		var steps: int = 14 if r < 120.0 else 24
		for k in range(steps):
			var a: float = TAU * float(k) / float(steps) + r * 0.013
			var cand: Vector2 = pos + Vector2(cos(a), sin(a)) * r
			if is_on_land(cand):
				return cand
		r += 36.0
	return Vector2.INF


func nearest_safe_point(pos: Vector2, allow_boats: bool = true) -> Vector2:
	var found: Vector2 = _find_safe_point(pos, 648.0, allow_boats)
	if found != Vector2.INF:
		return found
	# запасной вариант: ближайший берег
	var start_isl: Dictionary = WorldData.island_by_id("start")
	var best: Vector2 = (start_isl.get("pos", Vector2(-10400.0, 5600.0)) as Vector2) + WorldData.dock_direction(start_isl) * 900.0
	var best_d: float = INF
	for island in islands_list:
		var c: Vector2 = island["pos"] as Vector2
		var dir: Vector2 = pos - c
		if dir.length() < 1.0:
			dir = Vector2.DOWN
		var ang: float = dir.angle()
		var cr: float = _coast_radius(island, ang)
		for frac in [0.86, 0.8, 0.72, 0.6, 0.45]:
			var cand: Vector2 = c + Vector2(cos(ang), sin(ang)) * cr * float(frac)
			if _is_solid_ground(cand):
				var d: float = cand.distance_squared_to(pos)
				if d < best_d:
					best_d = d
					best = cand
				break
	return best


func add_frozen_patch(pos: Vector2, radius: float = 72.0, life: float = 12.0) -> void:
	frozen_patches.append({"pos": pos, "radius": radius, "life": life, "life_max": life})
	if frozen_patches.size() > 190:
		frozen_patches.pop_front()
	queue_redraw()


# ---------------------------------------------------------------------------
# Лодки
# ---------------------------------------------------------------------------

func _boat_dock_pos(island: Dictionary) -> Vector2:
	var c: Vector2 = island["pos"] as Vector2
	var dir: Vector2 = WorldData.dock_direction(island)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var r: float = float(island.get("radius", 450.0))
	return c + dir * (r + 112.0) + perp * 58.0


func spawn_boat(island_id: String, type_id: String, only_if_missing: bool = false) -> Boat:
	var island: Dictionary = WorldData.island_by_id(island_id)
	if island.is_empty():
		return null
	var existing: Boat = null
	var raw_existing: Variant = boat_spots.get(island_id, null)
	if raw_existing != null and is_instance_valid(raw_existing as Object):
		existing = raw_existing as Boat
	else:
		boat_spots.erase(island_id)
	if existing != null and existing.boarded:
		return existing
	if existing != null:
		if only_if_missing or existing.type_id == type_id:
			return existing
		boats.erase(existing)
		existing.queue_free()
		boat_spots.erase(island_id)
	var scene: PackedScene = load("res://scenes/boat.tscn") as PackedScene
	var boat: Boat = null
	if scene != null:
		boat = scene.instantiate() as Boat
	if boat == null:
		boat = Boat.new()
	entities.add_child(boat)
	boat.setup(self, type_id)
	boat.global_position = _boat_dock_pos(island)
	boats.append(boat)
	boat_spots[island_id] = boat
	return boat


func _clear_unboarded_boats() -> void:
	var i: int = boats.size() - 1
	while i >= 0:
		var b: Boat = boats[i]
		if not is_instance_valid(b) or not b.boarded:
			boats.remove_at(i)
			if is_instance_valid(b):
				b.queue_free()
		i -= 1
	for key in boat_spots.keys():
		var v: Variant = boat_spots[key]
		if not is_instance_valid(v as Object) or not boats.has(v as Boat):
			boat_spots.erase(key)


func request_boat(island_id: String, type_id: String) -> String:
	if player == null:
		return "Игрок не готов"
	var info: Dictionary = Boat.type_info(type_id)
	var price: int = int(info.get("price", 0))
	if not player.owned_boats.has(type_id):
		if player.coins < price:
			return "Не хватает монет: нужно %d" % price
		player.coins -= price
		player.owned_boats.append(type_id)
	player.active_boat_type = type_id
	_clear_unboarded_boats()
	spawn_boat(island_id, type_id)
	save_game()
	return ""


# ---------------------------------------------------------------------------
# Взаимодействия
# ---------------------------------------------------------------------------

func _find_interaction() -> Dictionary:
	if player == null:
		return {}
	if player.in_boat:
		return {"type": "leave_boat", "hint": "Сойти на берег"}
	var best: Dictionary = {}
	var npc_best: float = 138.0
	for npc in npcs:
		if not is_instance_valid(npc):
			continue
		var ndist: float = npc.global_position.distance_to(player.global_position)
		if ndist < npc_best:
			npc_best = ndist
			best = {"type": "npc", "npc": npc, "hint": "Говорить: %s" % npc.display_name}
	var boat_best: float = 175.0
	for boat in boats:
		if not is_instance_valid(boat) or boat.boarded:
			continue
		var bdist: float = boat.global_position.distance_to(player.global_position)
		if bdist < boat_best:
			boat_best = bdist
			best = {"type": "boat", "boat": boat, "hint": "Сесть в лодку"}
	for i in range(pickups.size()):
		var pk: Dictionary = pickups[i]
		var pdist: float = (pk["pos"] as Vector2).distance_to(player.global_position)
		if pdist < 96.0:
			best = {"type": "pickup", "index": i, "hint": "Подобрать: %s" % FruitData.fruit_name(String(pk["fruit_id"]))}
	return best


func try_interact() -> void:
	if player == null or hud == null or hud.is_modal_open() or not game_started:
		return
	var it: Dictionary = _find_interaction()
	if it.is_empty():
		return
	match String(it.get("type", "")):
		"leave_boat":
			_leave_boat_to_shore()
		"pickup":
			_pickup_fruit(int(it.get("index", -1)))
		"boat":
			var boat: Boat = it.get("boat") as Boat
			player.board_boat(boat)
		"npc":
			var npc: Npc = it.get("npc") as Npc
			_talk_to_npc(npc)


func _leave_boat_to_shore() -> void:
	if player == null or not player.in_boat or player.active_boat == null:
		return
	var boat: Boat = player.active_boat
	var safe: Vector2 = _find_safe_point(boat.global_position, 252.0, false)
	if safe == Vector2.INF:
		if hud != null:
			hud.toast("Рядом нет берега или причала")
		return
	player.leave_boat(safe)


func _talk_to_npc(npc: Npc) -> void:
	if npc == null:
		return
	if npc.role == "home_point":
		var hp: Vector2 = _landing_point(WorldData.island_by_id(npc.island_id), (npc.global_position - _island_center(npc.island_id)) + Vector2(0.0, 58.0))
		player.set_home_point(npc.island_id, hp)
		player.heal_full()
		if hud != null:
			hud.toast("Точка дома установлена: Центральный город")
		if fx != null:
			fx.spawn_ring(npc.global_position, Color("#8CCBFF"), 150.0, 0.55)
			fx.spawn_burst(npc.global_position, Color("#CBE6FF"), 20, 220.0)
		save_game()
		return
	if hud != null:
		hud.open_npc_modal(npc.role, npc.island_id, npc.display_name)


func _island_center(island_id: String) -> Vector2:
	var island: Dictionary = WorldData.island_by_id(island_id)
	if island.is_empty():
		return Vector2.ZERO
	return island.get("pos", Vector2.ZERO) as Vector2


func _pickup_fruit(index: int) -> void:
	if player == null or index < 0 or index >= pickups.size():
		return
	var pk: Dictionary = pickups[index]
	pickups.remove_at(index)
	var fid: String = String(pk.get("fruit_id", ""))
	if fid == "":
		return
	player.fruit_inventory.append(fid)
	if hud != null:
		hud.toast("Подобран плод: %s (в сундук)" % FruitData.fruit_name(fid))
	if fx != null:
		var fcol: Color = Color("#8CCBFF")
		var fd: Dictionary = FruitData.fruit(fid)
		if not fd.is_empty():
			fcol = fd.get("color", fcol) as Color
		fx.spawn_ring(pk["pos"] as Vector2, fcol, 90.0, 0.4)
		fx.spawn_burst(pk["pos"] as Vector2, fcol, 10, 170.0)
	queue_redraw()
	save_game()


func _nearest_island_id(pos: Vector2) -> String:
	var best_id: String = "start"
	var best_d: float = INF
	for island in islands_list:
		var d: float = (island["pos"] as Vector2).distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best_id = String(island.get("id", ""))
	return best_id


func quest_island_for_player() -> String:
	if player == null:
		return "start"
	if active_quest_island != "" and not WorldData.island_by_id(active_quest_island).is_empty():
		return active_quest_island
	if player.active_quest != "" and not WorldData.island_by_id(player.active_quest).is_empty():
		return player.active_quest
	return _nearest_island_id(player.global_position)


func _refresh_compass_target(announce: bool) -> void:
	if player == null or islands_list.is_empty():
		return
	var target: Dictionary = WorldData.compass_target(player.level, islands_list)
	var tid: String = String(target.get("id", ""))
	if tid == "" or tid == compass_island_id:
		return
	compass_island_id = tid
	if announce and hud != null:
		hud.toast("Новый остров: %s (Lv. %d+)" % [String(target.get("name", "")), int(target.get("level_min", 1))])


func compass_target_info() -> Dictionary:
	if compass_island_id != "":
		for isl in islands_list:
			if String(isl.get("id", "")) == compass_island_id:
				return isl
	if player != null and not islands_list.is_empty():
		return WorldData.compass_target(player.level, islands_list)
	return {}


# ---------------------------------------------------------------------------
# Квесты, гача, магазины, техники, плоды
# ---------------------------------------------------------------------------

func quest_offers(island_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var island: Dictionary = WorldData.island_by_id(island_id)
	if island.is_empty():
		return out
	var all_offers: Array[Dictionary] = WorldData.quest_offers(island)
	for off in all_offers:
		var kinds: Array = off.get("target_kinds", []) as Array
		if player != null:
			var hostile_any: bool = false
			for k in kinds:
				if not WorldData.kind_aligned(String(k), player.faction):
					hostile_any = true
					break
			if not hostile_any:
				continue
		out.append(off)
	return out


func quest_offer_by_id(island_id: String, offer_id: String) -> Dictionary:
	if island_id == "" or offer_id == "":
		return {}
	for off in quest_offers(island_id):
		if String(off.get("id", "")) == offer_id:
			return off
	return {}


func quest_offer_key(island_id: String, offer_id: String) -> String:
	return "%s:%s" % [island_id, offer_id]


func quest_offer_completed(island_id: String, offer_id: String) -> bool:
	return completed_quests.has(quest_offer_key(island_id, offer_id))


func quest_offer_is_active(island_id: String, offer_id: String) -> bool:
	return active_quest_island != "" and active_quest_island == island_id and active_quest_id == offer_id


func quest_required(island_id: String) -> int:
	var offers: Array[Dictionary] = quest_offers(island_id)
	if offers.is_empty():
		return 1
	return maxi(1, int(offers[0].get("count", 1)))


func take_quest_offer(island_id: String, offer_id: String) -> String:
	if player == null:
		return "Игрок не готов"
	var island: Dictionary = WorldData.island_by_id(island_id)
	if island.is_empty():
		return "Здесь нет квеста"
	var offer: Dictionary = quest_offer_by_id(island_id, offer_id)
	if offer.is_empty():
		return "Этот квест недоступен"
	if quest_offer_is_active(island_id, offer_id):
		return "Квест уже активен"
	active_quest_id = offer_id
	active_quest_island = island_id
	active_quest_offer = offer.duplicate(true)
	quest_progress = 0
	quest_target = maxi(1, int(offer.get("count", 1)))
	player.active_quest = island_id
	_respawn_island_quest_enemies(island)
	if hud != null:
		hud.toast("Квест взят: %s (цель %d)" % [String(offer.get("title", "Квест")), quest_target])
	save_game()
	return ""


func take_quest(island_id: String) -> String:
	var offers: Array[Dictionary] = quest_offers(island_id)
	if offers.is_empty():
		return "Здесь нет квеста"
	var pick: Dictionary = offers[0]
	for off in offers:
		if String(off.get("id", "")) == "mob":
			pick = off
			break
	return take_quest_offer(island_id, String(pick.get("id", "")))


func _respawn_island_quest_enemies(island: Dictionary) -> void:
	var island_id: String = String(island.get("id", ""))
	# Убираем старых врагов острова и отложенные респавны, чтобы все бойцы
	# появились в боевой зоне с безопасной дистанцией от игрока, NPC квеста и причала.
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		if not is_instance_valid(e) or e.island_id == island_id:
			enemies.remove_at(i)
			if is_instance_valid(e):
				e.queue_free()
		i -= 1
	var qi: int = respawn_queue.size() - 1
	while qi >= 0:
		if String((respawn_queue[qi] as Dictionary).get("island_id", "")) == island_id:
			respawn_queue.remove_at(qi)
		qi -= 1
	_spawn_island_enemies(island)


func _complete_active_quest(enemy: Enemy) -> void:
	if player == null or active_quest_id == "" or active_quest_island == "":
		return
	var offer: Dictionary = active_quest_offer
	if offer.is_empty():
		return
	var kinds: Array = offer.get("target_kinds", []) as Array
	if not kinds.has(enemy.kind):
		return
	quest_progress += 1
	var req: int = maxi(1, quest_target)
	var qtitle: String = String(offer.get("title", "Квест"))
	if quest_progress < req:
		if hud != null:
			hud.toast("Квест «%s»: %d / %d" % [qtitle, quest_progress, req])
		return
	# Мгновенное начисление награды и сброс активного квеста для повтора в 1 тап.
	var xp_reward: float = float(offer.get("xp_reward", 100))
	var coin_reward: int = int(offer.get("coin_reward", 100))
	var done_island: String = active_quest_island
	var done_id: String = active_quest_id
	var key: String = quest_offer_key(done_island, done_id)
	if not completed_quests.has(key):
		completed_quests.append(key)
	player.add_coins(coin_reward)
	player.gain_xp(xp_reward)
	active_quest_id = ""
	active_quest_island = ""
	active_quest_offer = {}
	quest_progress = 0
	quest_target = 0
	player.active_quest = ""
	if hud != null:
		hud.toast("Квест выполнен! +%d XP / +%d монет" % [int(round(xp_reward)), coin_reward])
		hud.toast("«%s» — нажмите «Взять снова» у NPC" % qtitle)
	if fx != null:
		fx.spawn_ring(player.global_position, Color("#F2C14E"), 150.0, 0.6)
		fx.spawn_shockwave(player.global_position, Color("#FFE680"), 180.0, 0.45)
		fx.spawn_burst(player.global_position, Color("#FFE680"), 22, 260.0)
	save_game()


func gacha_cost() -> int:
	if player == null:
		return 25000
	return 25000 + 150 * player.level


func perform_gacha_spin() -> Dictionary:
	if player == null:
		return {}
	var now: float = Time.get_unix_time_from_system()
	if now < player.gacha_ready_at:
		return {}
	var cost: int = gacha_cost()
	if player.coins < cost:
		return {}
	player.coins -= cost
	player.gacha_ready_at = now + 120.0
	var result: Dictionary = FruitData.gacha_roll(rng)
	save_game()
	return result


func _fruit_rarity_price(rarity: String) -> int:
	match rarity:
		"common":
			return 1200
		"uncommon":
			return 3500
		"rare":
			return 9000
		"legendary":
			return 24000
		_:
			return 1200


func fruit_price(fruit_id: String) -> int:
	var fd: Dictionary = FruitData.fruit(fruit_id)
	if fd.is_empty():
		return 0
	return _fruit_rarity_price(String(fd.get("rarity", "common")))


func buy_fruit(fruit_id: String) -> String:
	if player == null:
		return "Игрок не готов"
	var fd: Dictionary = FruitData.fruit(fruit_id)
	if fd.is_empty():
		return "Неизвестный плод"
	var price: int = _fruit_rarity_price(String(fd.get("rarity", "common")))
	if player.coins < price:
		return "Не хватает монет: нужно %d" % price
	player.coins -= price
	player.fruit_inventory.append(fruit_id)
	if hud != null:
		hud.toast("Куплен плод: %s (в сундук)" % String(fd.get("name", "Плод")))
	save_game()
	return ""


func eat_fruit_from_storage(index: int) -> bool:
	if player == null:
		return false
	if index < 0 or index >= player.fruit_inventory.size():
		return false
	var fid: String = player.fruit_inventory[index]
	player.fruit_inventory.remove_at(index)
	var old_fruit: String = player.current_fruit
	if old_fruit != "":
		player.fruit_inventory.append(old_fruit)
	player.set_current_fruit(fid)
	if hud != null:
		hud.toast("Съеден плод: %s" % FruitData.fruit_name(fid))
	if fx != null:
		var fd: Dictionary = FruitData.fruit(fid)
		var fcol: Color = Color("#8CCBFF")
		if not fd.is_empty():
			fcol = fd.get("color", fcol) as Color
		fx.spawn_ring(player.global_position, fcol, 110.0, 0.45)
		fx.spawn_burst(player.global_position, fcol, 14, 220.0)
	save_game()
	return true


func drop_fruit_from_storage(index: int) -> bool:
	if player == null:
		return false
	if index < 0 or index >= player.fruit_inventory.size():
		return false
	var fid: String = player.fruit_inventory[index]
	player.fruit_inventory.remove_at(index)
	_drop_fruit_at_player(fid)
	save_game()
	return true


func drop_fruit_id(fruit_id: String) -> bool:
	if player == null:
		return false
	var idx: int = player.fruit_inventory.find(fruit_id)
	if idx < 0:
		return false
	return drop_fruit_from_storage(idx)


func _drop_fruit_at_player(fid: String) -> void:
	if player == null:
		return
	var pos: Vector2 = player.global_position + player.facing * 42.0
	if not _is_solid_ground(pos):
		pos = _landing_point(WorldData.island_by_id(_nearest_island_id(player.global_position)), pos - _island_center(_nearest_island_id(player.global_position)))
	if not _is_solid_ground(pos):
		pos = player.global_position
	pickups.append({"pos": pos, "fruit_id": fid})
	if hud != null:
		hud.toast("Плод выброшен на землю: %s" % FruitData.fruit_name(fid))
	if fx != null:
		fx.spawn_ring(pos, Color("#8CCBFF"), 70.0, 0.35)
	queue_redraw()


func eat_fruit_id(fruit_id: String) -> bool:
	if player == null:
		return false
	var idx: int = player.fruit_inventory.find(fruit_id)
	if idx < 0:
		return false
	return eat_fruit_from_storage(idx)


func _technique_price(tech: String) -> int:
	match tech:
		"air_jump":
			return 400
		"aura":
			return 500
		"instinct":
			return 750
		_:
			return 0


func technique_price(tech: String) -> int:
	return _technique_price(tech)


func learn_technique(tech: String) -> String:
	if player == null:
		return "Игрок не готов"
	if not player.techniques.has(tech):
		return "Неизвестная техника"
	if bool(player.techniques.get(tech, false)):
		return "Техника уже изучена"
	var price: int = _technique_price(tech)
	if player.coins < price:
		return "Не хватает монет: нужно %d" % price
	player.coins -= price
	player.techniques[tech] = true
	if tech == "instinct":
		player.dodge_charges = player.dodge_max_charges()
	if hud != null:
		hud.toast("Изучена техника: %s" % _technique_name(tech))
	if fx != null:
		fx.spawn_ring(player.global_position, Color("#8CCBFF"), 120.0, 0.5)
		fx.spawn_burst(player.global_position, Color("#D2E9FF"), 16, 220.0)
	save_game()
	return ""


func _technique_name(tech: String) -> String:
	match tech:
		"air_jump":
			return "Воздушный прыжок"
		"aura":
			return "Аура"
		"instinct":
			return "Инстинкт"
		_:
			return tech


func toggle_technique(tech: String) -> bool:
	if player == null:
		return false
	if not bool(player.techniques.get(tech, false)):
		return false
	if tech == "aura":
		player.aura_active = not player.aura_active
	elif tech == "instinct":
		player.instinct_active = not player.instinct_active
		player.dodge_charges = mini(player.dodge_charges, player.dodge_max_charges())
	else:
		return false
	if fx != null:
		fx.spawn_ring(player.global_position, Color("#B08CFF") if tech == "aura" else Color("#8CCBFF"), 100.0, 0.4)
	save_game()
	return true


func weapon_upgrade_cost() -> int:
	if player == null:
		return 600
	return 600 * (player.weapon_level + 1)


func buy_weapon_upgrade() -> String:
	if player == null:
		return "Игрок не готов"
	if player.weapon_level >= 10:
		return "Максимальная заточка"
	var cost: int = weapon_upgrade_cost()
	if player.coins < cost:
		return "Не хватает монет: нужно %d" % cost
	player.coins -= cost
	player.weapon_level += 1
	if hud != null:
		hud.toast("Меч улучшен до +%d" % player.weapon_level)
	if fx != null:
		fx.spawn_ring(player.global_position, Color("#F2C14E"), 110.0, 0.45)
		fx.spawn_burst(player.global_position, Color("#FFE680"), 14, 200.0)
	save_game()
	return ""


func buy_heal() -> String:
	if player == null:
		return "Игрок не готов"
	if player.hp >= player.max_hp - 0.5:
		return "Здоровье уже полное"
	var cost: int = 80
	if player.coins < cost:
		return "Не хватает монет: нужно %d" % cost
	player.coins -= cost
	player.heal_full()
	if hud != null:
		hud.toast("Здоровье восстановлено")
	save_game()
	return ""


# ---------------------------------------------------------------------------
# Гибель врагов, награды, респавн
# ---------------------------------------------------------------------------

func on_enemy_killed(enemy: Enemy) -> void:
	if enemy == null or not enemies.has(enemy):
		return
	enemies.erase(enemy)
	var coin_gain: int = enemy.coin_reward
	var xp_gain: float = enemy.xp_reward
	if player != null:
		player.add_coins(coin_gain)
		player.gain_xp(xp_gain)
	if fx != null:
		fx.spawn_burst(enemy.global_position, enemy.base_color, 26 if enemy.is_boss else 12, 330.0 if enemy.is_boss else 210.0)
		fx.spawn_ring(enemy.global_position, enemy.base_color.lightened(0.35), 160.0 if enemy.is_boss else 85.0, 0.48)
		fx.spawn_damage(enemy.global_position + Vector2(0.0, -58.0), float(coin_gain), Color("#F2C14E"), enemy.is_boss)
	if enemy.is_boss and hud != null:
		hud.toast("Босс повержен: %s Lv.%d · +%d монет" % [enemy.display_name, enemy.level, coin_gain])
	if player != null and active_quest_id != "" and active_quest_island == enemy.island_id:
		_complete_active_quest(enemy)
	var rdata: Dictionary = {"kind": enemy.kind, "name": enemy.display_name, "level": enemy.level}
	respawn_queue.append({
		"time": world_time + KILL_RESPAWN_DELAY,
		"island_id": enemy.island_id,
		"data": rdata,
		"index": enemy.slot_index,
		"boss": enemy.is_boss
	})
	respawn_seq += 1
	kills_since_save += 1
	if enemy.is_boss or kills_since_save >= 5:
		save_game()


func teleport_to_island(island_id: String) -> void:
	var island: Dictionary = WorldData.island_by_id(island_id)
	if island.is_empty() or player == null:
		return
	if player.in_boat:
		var old_boat: Boat = player.active_boat
		if old_boat != null and is_instance_valid(old_boat):
			old_boat.boarded = false
			old_boat.velocity = Vector2.ZERO
		player.in_boat = false
		player.active_boat = null
	var dir: Vector2 = WorldData.dock_direction(island)
	var r: float = float(island.get("radius", 450.0))
	var dest: Vector2 = _landing_point(island, dir * r * 0.74)
	player.global_position = dest
	player.velocity = Vector2.ZERO
	player.water_knockback = 0.0
	player.invuln_timer = maxf(player.invuln_timer, 1.0)
	if fx != null:
		fx.spawn_ring(dest, Color("#8C7BFF"), 160.0, 0.55)
		fx.spawn_burst(dest, Color("#B8A6FF"), 22, 270.0)
	if camera != null:
		camera.global_position = dest + CAMERA_OFFSET
		camera.reset_smoothing()
	spawn_boat(island_id, player.active_boat_type, true)
	if hud != null:
		hud.toast("Портальный переход: %s" % String(island.get("name", "")))
	save_game()


# ---------------------------------------------------------------------------
# Кадровые обновления
# ---------------------------------------------------------------------------

func shake_camera(duration: float, strength: float) -> void:
	if duration <= 0.0 or strength <= 0.0:
		return
	if shake_timer <= 0.0:
		shake_duration = maxf(0.01, duration)
	else:
		shake_duration = maxf(shake_duration, duration)
	shake_timer = maxf(shake_timer, duration)
	shake_strength = maxf(shake_strength, strength)


func _process(delta: float) -> void:
	world_time += delta
	if player != null and camera != null:
		camera.global_position = player.global_position + CAMERA_OFFSET
		if shake_timer > 0.0:
			shake_timer = maxf(0.0, shake_timer - delta)
			var sk: float = clampf(shake_timer / maxf(shake_duration, 0.01), 0.0, 1.0)
			camera.offset = Vector2(sin(world_time * 147.0), cos(world_time * 131.0)) * shake_strength * sk
			if shake_timer <= 0.0:
				shake_strength = 0.0
				camera.offset = Vector2.ZERO
		elif camera.offset != Vector2.ZERO:
			camera.offset = Vector2.ZERO
	if player != null and player.level != _compass_level:
		_compass_level = player.level
		_refresh_compass_target(true)
	# Слой main рисует только динамику (пятна льда и подбираемые плоды),
	# поэтому перерисовываем его лишь при наличии активных пятен.
	redraw_timer -= delta
	if redraw_timer <= 0.0 and (not frozen_patches.is_empty() or not pickups.is_empty()):
		redraw_timer = 0.1
		queue_redraw()
	activation_timer -= delta
	if activation_timer <= 0.0:
		activation_timer = 0.25
		_update_enemy_activation()
	hint_timer -= delta
	if hint_timer <= 0.0:
		hint_timer = HINT_UPDATE_INTERVAL
		if game_started and not is_modal_open() and player != null:
			interaction_hint = String(_find_interaction().get("hint", ""))
		else:
			interaction_hint = ""


func _update_enemy_activation() -> void:
	if player == null:
		return
	var cam_pos: Vector2 = camera.global_position if camera != null else player.global_position
	var near_d2: float = ENEMY_NEAR_DIST * ENEMY_NEAR_DIST
	var active_d2: float = ENEMY_ACTIVE_DIST * ENEMY_ACTIVE_DIST
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var d2: float = e.global_position.distance_squared_to(cam_pos)
		if d2 > active_d2:
			e.apply_lod(2)
		elif d2 > near_d2:
			e.apply_lod(1)
		else:
			e.apply_lod(0)
	for npc in npcs:
		if not is_instance_valid(npc):
			continue
		var npc_near: bool = npc.global_position.distance_squared_to(cam_pos) < active_d2
		if npc.visible != npc_near:
			npc.visible = npc_near
	for boat in boats:
		if not is_instance_valid(boat):
			continue
		var boat_near: bool = boat.global_position.distance_squared_to(cam_pos) < active_d2 or boat.boarded
		if boat.visible != boat_near:
			boat.visible = boat_near
		if boat.is_physics_processing() != boat_near:
			boat.set_physics_process(boat_near)
	for iv in island_views:
		if not is_instance_valid(iv):
			continue
		var cull_dist: float = iv.cull_radius()
		var view_near: bool = iv.global_position.distance_squared_to(cam_pos) < cull_dist * cull_dist
		if iv.visible != view_near:
			iv.visible = view_near


func _physics_process(delta: float) -> void:
	if not game_started or is_modal_open() or player == null:
		return
	_update_projectiles(delta)
	_update_frozen_patches(delta)
	_update_respawns()
	_update_auto_board()
	autosave_timer -= delta
	if autosave_timer <= 0.0:
		autosave_timer = AUTOSAVE_INTERVAL
		save_game()


func _update_auto_board() -> void:
	if player == null or player.in_boat:
		return
	if is_on_land(player.global_position):
		return
	for boat in boats:
		if not is_instance_valid(boat) or boat.boarded:
			continue
		if boat.global_position.distance_to(player.global_position) < 46.0:
			player.board_boat(boat)
			break


func _update_frozen_patches(delta: float) -> void:
	var had_any: bool = not frozen_patches.is_empty()
	var i: int = frozen_patches.size() - 1
	while i >= 0:
		var patch: Dictionary = frozen_patches[i]
		patch["life"] = float(patch["life"]) - delta
		if float(patch["life"]) <= 0.0:
			frozen_patches.remove_at(i)
		else:
			frozen_patches[i] = patch
		i -= 1
	if had_any and frozen_patches.is_empty():
		queue_redraw()


func _update_respawns() -> void:
	var qi: int = respawn_queue.size() - 1
	while qi >= 0:
		var item: Dictionary = respawn_queue[qi]
		if world_time >= float(item["time"]):
			respawn_queue.remove_at(qi)
			var isl: Dictionary = WorldData.island_by_id(String(item["island_id"]))
			if not isl.is_empty():
				_spawn_enemy(isl, item["data"] as Dictionary, int(item["index"]), bool(item["boss"]))
		qi -= 1


# ---------------------------------------------------------------------------
# Проектили
# ---------------------------------------------------------------------------

func _launch_projectile(origin: Vector2, dir: Vector2, speed: float, color: Color, radius: float, damage: float, life: float, element: String, aoe: float = 0.0, pierce: bool = false, knockback: float = 120.0, slow: float = 0.0, stun: float = 0.0) -> void:
	if fx != null:
		fx.wake()
	projectiles.append({
		"pos": origin, "vel": dir.normalized() * speed, "color": color, "radius": radius,
		"damage": damage, "life": life, "element": element, "aoe": aoe, "pierce": pierce,
		"knockback": knockback, "slow": slow, "stun": stun, "hit": {}, "exploded": false
	})


func _update_projectiles(delta: float) -> void:
	var i: int = projectiles.size() - 1
	while i >= 0:
		var p: Dictionary = projectiles[i]
		var pos: Vector2 = p["pos"] as Vector2
		var vel: Vector2 = p["vel"] as Vector2
		pos += vel * delta
		p["pos"] = pos
		p["life"] = float(p["life"]) - delta
		var prad: float = float(p["radius"])
		var hit_map: Dictionary = p["hit"] as Dictionary
		var removed: bool = false
		var ei: int = enemies.size() - 1
		while ei >= 0:
			var enemy: Enemy = enemies[ei]
			ei -= 1
			if not is_instance_valid(enemy) or enemy.dead:
				continue
			var eid: int = enemy.get_instance_id()
			if hit_map.has(eid):
				continue
			if enemy.global_position.distance_to(pos) > prad + enemy.body_radius:
				continue
			hit_map[eid] = true
			var kb: Vector2 = vel.normalized() * float(p["knockback"])
			enemy.take_damage(float(p["damage"]), String(p["element"]), kb, float(p["slow"]), float(p["stun"]))
			var aoe: float = float(p["aoe"])
			if aoe > 0.0 and not bool(p.get("exploded", false)):
				p["exploded"] = true
				_explode_at(pos, aoe, float(p["damage"]) * 0.65, String(p["element"]), float(p["knockback"]) * 0.8, p["color"] as Color)
			if not bool(p["pierce"]):
				removed = true
				break
		if not removed and float(p["life"]) <= 0.0:
			var aoe2: float = float(p["aoe"])
			if aoe2 > 0.0 and not bool(p.get("exploded", false)):
				p["exploded"] = true
				_explode_at(pos, aoe2, float(p["damage"]) * 0.65, String(p["element"]), float(p["knockback"]) * 0.8, p["color"] as Color)
			removed = true
		if removed:
			projectiles.remove_at(i)
			if fx != null:
				fx.spawn_burst(pos, p["color"] as Color, 5, 130.0)
		else:
			projectiles[i] = p
		i -= 1


func _explode_at(pos: Vector2, radius: float, damage: float, element: String, knockback: float, color: Color, slow: float = 0.0, stun: float = 0.0) -> void:
	if fx != null:
		fx.spawn_ring(pos, color, radius, 0.36)
		fx.spawn_burst(pos, color, 12, 240.0)
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		if e.global_position.distance_to(pos) <= radius + e.body_radius:
			var d: Vector2 = e.global_position - pos
			if d.length() < 1.0:
				d = Vector2.RIGHT
			e.take_damage(damage, element, d.normalized() * knockback, slow, stun)


# ---------------------------------------------------------------------------
# Навыки плодов (24 навыка, Z / X / C у каждого из 8 плодов)
# ---------------------------------------------------------------------------

func _travel_point(origin: Vector2, dir: Vector2, max_dist: float) -> Vector2:
	var last: Vector2 = origin
	var dist: float = 0.0
	while dist + 12.0 <= max_dist:
		dist += 12.0
		var cand: Vector2 = origin + dir * dist
		if can_player_enter(cand):
			last = cand
		else:
			break
	return last


func _nearest_enemy(origin: Vector2, max_dist: float) -> Enemy:
	var best: Enemy = null
	var best_d: float = max_dist
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = e.global_position.distance_to(origin)
		if d <= best_d:
			best_d = d
			best = e
	return best


func _hit_circle(center: Vector2, radius: float, damage: float, element: String, knockback: float, slow: float = 0.0, stun: float = 0.0) -> void:
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		if e.global_position.distance_to(center) <= radius + e.body_radius:
			var d: Vector2 = e.global_position - center
			if d.length() < 1.0:
				d = Vector2.RIGHT
			e.take_damage(damage, element, d.normalized() * knockback, slow, stun)


func _hit_cone(origin: Vector2, dir: Vector2, radius: float, half_angle: float, damage: float, element: String, knockback: float, slow: float = 0.0, stun: float = 0.0) -> void:
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		var to_e: Vector2 = e.global_position - origin
		var dist: float = to_e.length() - e.body_radius
		if dist > radius:
			continue
		if dist > 30.0 and absf(dir.angle_to(to_e)) > half_angle:
			continue
		e.take_damage(damage, element, dir * knockback, slow, stun)


func _hit_segment(a: Vector2, b: Vector2, width: float, damage: float, element: String, knockback: float, slow: float = 0.0, stun: float = 0.0) -> void:
	var ab: Vector2 = b - a
	var len_sq: float = maxf(ab.length_squared(), 0.001)
	var ndir: Vector2 = ab.normalized()
	if ndir.length() < 0.5:
		ndir = Vector2.RIGHT
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		var t: float = clampf((e.global_position - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		if e.global_position.distance_to(closest) <= width + e.body_radius:
			e.take_damage(damage, element, ndir * knockback, slow, stun)


func cast_fruit_skill(fruit_id: String, slot: int, origin: Vector2, dir: Vector2, caster: Player) -> void:
	if caster == null:
		return
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var fdata: Dictionary = FruitData.fruit(fruit_id)
	if fdata.is_empty():
		return
	var skills: Array = fdata.get("skills", []) as Array
	if slot < 0 or slot >= skills.size():
		return
	var sk: Dictionary = skills[slot] as Dictionary
	var kind: String = String(sk.get("kind", ""))
	var base_dmg: float = 24.0 + float(caster.level) * 1.75 + float(int(caster.stats.get("fruit", 1))) * 3.4 + caster.get_fruit_mastery(fruit_id) * 0.16
	if caster.aura_active:
		base_dmg *= 1.2
	var fcol: Color = fdata.get("color", Color("#8CCBFF")) as Color
	match kind:
		"whirlwind":
			_hit_circle(origin, 138.0, base_dmg, "wind", 190.0)
			if fx != null:
				fx.spawn_ring(origin, fcol, 140.0, 0.36)
				fx.spawn_burst(origin, fcol, 16, 260.0)
				fx.spawn_slash(origin, dir.angle(), fcol, 132.0, 6.0, 0.3)
		"burst":
			_hit_cone(origin, dir, 200.0, 0.75, base_dmg * 1.15, "wind", 440.0, 0.0, 0.15)
			if fx != null:
				fx.spawn_ring(origin + dir * 70.0, fcol, 150.0, 0.32)
				fx.spawn_burst(origin + dir * 80.0, fcol, 14, 300.0)
		"tornado":
			_launch_projectile(origin + dir * 44.0, dir, 150.0, fcol, 52.0, base_dmg * 1.3, 1.25, "wind", 0.0, true, 120.0, 0.8, 0.0)
			if fx != null:
				fx.spawn_ring(origin, fcol, 170.0, 0.4)
		"slash":
			_hit_cone(origin, dir, 162.0, 0.72, base_dmg * 1.05, "physical", 120.0)
			if fx != null:
				fx.spawn_slash(origin, dir.angle(), fcol, 150.0, 1.6, 0.26)
		"cross":
			var perp: Vector2 = dir.rotated(PI * 0.5)
			_hit_cone(origin, dir, 185.0, 0.42, base_dmg * 1.15, "physical", 160.0)
			_hit_cone(origin, perp, 185.0, 0.42, base_dmg * 1.15, "physical", 160.0)
			_hit_cone(origin, -perp, 185.0, 0.42, base_dmg * 1.15, "physical", 160.0)
			if fx != null:
				fx.spawn_slash(origin, dir.angle(), fcol, 170.0, 1.0, 0.28)
				fx.spawn_slash(origin, perp.angle(), fcol, 170.0, 1.0, 0.28)
		"flurry":
			for k in range(3):
				var fk: float = float(k)
				_hit_cone(origin, dir, 205.0, 1.0, base_dmg * 0.62, "physical", 110.0 + fk * 20.0)
				if fx != null:
					fx.spawn_slash(origin + dir * 10.0, dir.angle() + (fk - 1.0) * 0.35, fcol, 190.0 - fk * 14.0, 1.5, 0.3 + fk * 0.08)
			if fx != null:
				fx.spawn_ring(origin, fcol, 150.0, 0.35)
		"fireball":
			_launch_projectile(origin + dir * 34.0, dir, 560.0, fcol, 16.0, base_dmg * 1.15, 1.5, "fire", 88.0, false, 150.0)
		"fire_dash":
			var target: Vector2 = _travel_point(origin, dir, 190.0)
			caster.global_position = target
			caster.invuln_timer = maxf(caster.invuln_timer, 0.35)
			if fx != null:
				for k in range(1, 5):
					fx.spawn_burst(origin.lerp(target, float(k) / 4.0), fcol, 6, 130.0)
				fx.spawn_ring(target, fcol, 120.0, 0.34)
			_hit_circle(origin.lerp(target, 0.5), 122.0, base_dmg * 1.1, "fire", 180.0)
		"inferno":
			var center: Vector2 = _travel_point(origin, dir, 80.0)
			_hit_circle(center, 255.0, base_dmg * 1.4, "fire", 260.0, 2.0)
			if fx != null:
				fx.spawn_ring(origin, fcol, 250.0, 0.5)
				var perp2: Vector2 = dir.orthogonal()
				for k in range(3):
					var off: Vector2 = dir * (float(k - 1) * 80.0) + perp2 * (float((k + 1) % 3 - 1) * 70.0)
					fx.spawn_ring(center + off, Color("#FFB35C"), 120.0, 0.42)
					fx.spawn_burst(center + off, fcol, 10, 230.0)
		"ice_shard":
			_launch_projectile(origin + dir * 30.0, dir, 640.0, fcol, 12.0, base_dmg * 1.05, 1.15, "ice", 0.0, false, 120.0, 2.6, 0.25)
		"frost_nova":
			_hit_circle(origin, 195.0, base_dmg * 0.9, "ice", 80.0, 3.0, 0.9)
			if fx != null:
				fx.spawn_ring(origin, fcol, 195.0, 0.45)
				fx.spawn_burst(origin, fcol, 20, 280.0)
		"ice_bridge":
			for k in range(10):
				var p: Vector2 = origin + dir * (float(k) * 62.0)
				add_frozen_patch(p, 74.0, 14.0)
				if k % 2 == 0 and fx != null:
					fx.spawn_burst(p, Color("#CFF5FF"), 4, 80.0, 3.0)
			if fx != null:
				fx.spawn_ring(origin, fcol, 120.0, 0.35)
		"light_beam":
			var end: Vector2 = origin + dir * 540.0
			if fx != null:
				fx.spawn_bolt(origin, end, fcol, 0.3)
				fx.spawn_slash(origin, dir.angle(), fcol, 200.0, 0.5, 0.3)
			_hit_segment(origin, end, 44.0, base_dmg * 1.1, "light", 140.0)
		"flash":
			_hit_circle(origin, 225.0, base_dmg * 0.8, "light", 280.0, 0.0, 1.3)
			if fx != null:
				fx.spawn_ring(origin, Color("#FFE680"), 225.0, 0.45)
				fx.spawn_burst(origin, Color("#FFF2B8"), 24, 320.0)
		"flight":
			caster.start_flight(6.5)
		"magma_ball":
			_launch_projectile(origin + dir * 34.0, dir, 430.0, fcol, 24.0, base_dmg * 1.2, 1.5, "magma", 125.0, false, 220.0, 1.0, 0.0)
		"lava_wave":
			_hit_cone(origin, dir, 285.0, 0.55, base_dmg * 1.2, "magma", 230.0, 1.5)
			if fx != null:
				var wc: Vector2 = origin + dir * 120.0
				fx.spawn_slash(wc, dir.angle(), fcol, 150.0, 1.5, 0.35)
				fx.spawn_burst(wc, fcol, 18, 280.0)
		"eruption":
			var pdir: Vector2 = dir.orthogonal()
			for k in range(3):
				var ep: Vector2 = origin + dir * (120.0 + float(k) * 95.0) + pdir * (float(k - 1) * 95.0)
				_hit_circle(ep, 108.0, base_dmg * 0.85, "magma", 200.0)
				if fx != null:
					fx.spawn_ring(ep, fcol, 108.0, 0.38)
					fx.spawn_burst(ep, Color("#FFB35C"), 12, 230.0)
		"bolt":
			var target_e: Enemy = _nearest_enemy(origin, 560.0)
			if target_e != null:
				var tp: Vector2 = target_e.global_position
				if fx != null:
					fx.spawn_bolt(tp + Vector2(0.0, -320.0), tp, fcol, 0.28)
					fx.spawn_ring(tp, fcol, 80.0, 0.3)
				target_e.take_damage(base_dmg * 1.2, "thunder", Vector2.ZERO, 0.0, 0.65)
			else:
				var fp: Vector2 = origin + dir * 280.0
				if fx != null:
					fx.spawn_bolt(fp + Vector2(0.0, -320.0), fp, fcol, 0.28)
					fx.spawn_ring(fp, fcol, 70.0, 0.3)
		"shock":
			_hit_circle(origin, 235.0, base_dmg * 0.95, "thunder", 210.0, 0.0, 0.85)
			if fx != null:
				fx.spawn_ring(origin, fcol, 235.0, 0.4)
				fx.spawn_burst(origin, fcol, 18, 300.0)
		"storm":
			for pick in range(6):
				var best: Enemy = null
				var best_d: float = 600.0
				for e in enemies:
					if not is_instance_valid(e) or e.dead:
						continue
					var d: float = e.global_position.distance_to(origin)
					if d <= best_d and float(e.get_meta("storm_pick", 0.0)) < world_time:
						best_d = d
						best = e
				if best == null:
					break
				best.set_meta("storm_pick", world_time + 1.0)
				var tp2: Vector2 = best.global_position
				if fx != null:
					fx.spawn_bolt(tp2 + Vector2(float(pick % 3 - 1) * 46.0, -330.0), tp2, fcol, 0.3 + float(pick) * 0.05)
					fx.spawn_ring(tp2, fcol, 76.0, 0.3)
				best.take_damage(base_dmg * 1.0, "thunder", Vector2.ZERO, 0.0, 0.55)
			var any_storm: bool = false
			for e in enemies:
				if is_instance_valid(e) and not e.dead and e.global_position.distance_to(origin) <= 600.0:
					any_storm = true
					break
			if not any_storm:
				var fp2: Vector2 = origin + dir * 260.0
				if fx != null:
					fx.spawn_bolt(fp2 + Vector2(0.0, -320.0), fp2, fcol, 0.28)
					fx.spawn_ring(fp2, fcol, 76.0, 0.3)
		"portal_strike":
			var pdest: Vector2 = _travel_point(origin, dir, 180.0)
			caster.global_position = pdest
			caster.invuln_timer = maxf(caster.invuln_timer, 0.3)
			_hit_segment(origin, pdest, 70.0, base_dmg * 1.25, "portal", 180.0, 0.0, 0.1)
			if fx != null:
				fx.spawn_ring(origin, fcol, 100.0, 0.32)
				fx.spawn_ring(pdest, fcol, 130.0, 0.36)
				fx.spawn_burst(pdest, fcol, 14, 220.0)
		"portal_shift":
			var pshift: Vector2 = _travel_point(origin, dir, 320.0)
			caster.global_position = pshift
			caster.invuln_timer = maxf(caster.invuln_timer, 0.65)
			if fx != null:
				fx.spawn_ring(origin, fcol, 90.0, 0.3)
				fx.spawn_ring(pshift, fcol, 110.0, 0.34)
				fx.spawn_burst(pshift, fcol, 12, 190.0)
		"portal_map":
			if caster == player and hud != null:
				hud.open_modal("portal")
	# Уникальные VFX стихии для каждого из 8 плодов на Z / X / C.
	if fx != null:
		fx.spawn_fruit_vfx(fruit_id, slot, origin, dir, 140.0 + float(slot) * 22.0, fcol)


# ---------------------------------------------------------------------------
# Процедурная отрисовка мира
# ---------------------------------------------------------------------------

func _draw_ellipse_poly(center: Vector2, rx: float, ry: float, color: Color, steps: int = 22) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _draw() -> void:
	if islands_list.is_empty():
		return
	var view_center: Vector2 = player.global_position if player != null else Vector2.ZERO
	var vis: Vector2 = get_viewport_rect().size
	var zoom_v: float = camera.zoom.x if camera != null else 1.0
	var half: Vector2 = vis / maxf(zoom_v, 0.1) * 0.5 + Vector2(430.0, 430.0)
	var view_rect: Rect2 = Rect2(view_center - half, half * 2.0)
	for patch in frozen_patches:
		var pp: Vector2 = patch["pos"] as Vector2
		if not view_rect.has_point(pp):
			continue
		var pr: float = float(patch["radius"])
		var life_ratio: float = clampf(float(patch["life"]) / float(patch["life_max"]), 0.0, 1.0)
		var ice_col: Color = Color("#D6F4FF")
		ice_col.a = 0.5 + 0.38 * minf(1.0, life_ratio * 3.0)
		_draw_ellipse_poly(pp, pr, pr * 0.72, ice_col, 18)
		var core: Color = Color("#F4FCFF")
		core.a = 0.85
		_draw_ellipse_poly(pp + Vector2(-pr * 0.12, -pr * 0.1), pr * 0.56, pr * 0.38, core, 16)
		var crack: Color = Color("#7FCBE9")
		crack.a = 0.75
		draw_line(pp + Vector2(-pr * 0.5, 0.0), pp + Vector2(pr * 0.15, pr * 0.1), crack, 2.0, true)
		draw_line(pp + Vector2(pr * 0.15, pr * 0.1), pp + Vector2(pr * 0.46, -pr * 0.16), crack, 2.0, true)
	for pk in pickups:
		var pkp: Vector2 = pk["pos"] as Vector2
		if not view_rect.has_point(pkp):
			continue
		_draw_pickup(pk)


func _draw_pickup(pk: Dictionary) -> void:
	var pos: Vector2 = pk["pos"] as Vector2
	var fid: String = String(pk["fruit_id"])
	var fd: Dictionary = FruitData.fruit(fid)
	if fd.is_empty():
		return
	var phase: float = pos.x * 0.013 + pos.y * 0.017
	var bob: float = sin(world_time * 3.0 + phase) * 4.0
	var pal: Dictionary = WorldData.palette()
	# Единый процедурный рендерер плода: squircle, тень, глянец, черенок и аура редкости.
	FruitVisuals.draw_fruit_icon(self, fid, pos + Vector2(0.0, -10.0 + bob), 56.0, world_time + phase)
	var label: String = String(fd.get("name", "Плод"))
	var f: Font = ThemeDB.fallback_font
	var tw: float = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x + 22.0
	var box_rect: Rect2 = Rect2(pos.x - tw * 0.5, pos.y - 74.0 + bob, tw, 24.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["card"] as Color
	sb.set_corner_radius_all(8)
	draw_style_box(sb, box_rect)
	draw_string(f, Vector2(box_rect.position.x, box_rect.position.y + 16.0), label, HORIZONTAL_ALIGNMENT_CENTER, tw, 12, pal["text"] as Color)


