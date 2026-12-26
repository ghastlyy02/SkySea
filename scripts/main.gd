class_name SkySeaMain
extends Node2D

## SkySea — единый бесшовный океан Первого моря: мир, бой, лодки, NPC, сохранение.

const SAVE_PATH := "user://save.json"
const AUTOSAVE_INTERVAL := 20.0
const ENEMY_ACTIVE_DIST := 1750.0
const KILL_RESPAWN_DELAY := 25.0
const CAMERA_OFFSET := Vector2(0.0, -26.0)

@onready var ocean_view: OceanView = $OceanLayer/Ocean
@onready var camera: Camera2D = $Camera2D
@onready var entities: Node2D = $Entities
@onready var fx: FxLayer = $Fx
@onready var hud: GameHud = $HudLayer/Hud

var player: Player
var enemies: Array[Enemy] = []
var npcs: Array[Npc] = []
var boats: Array[Boat] = []
var pickups: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var frozen_patches: Array[Dictionary] = []
var respawn_queue: Array[Dictionary] = []
var boat_spots: Dictionary = {}
var islands_list: Array[Dictionary] = []
var quest_kills: Dictionary = {}
var completed_quests: Array[String] = []
var dark_mode: bool = false
var game_started: bool = false
var interaction_hint: String = ""
var world_time: float = 0.0
var autosave_timer: float = AUTOSAVE_INTERVAL
var redraw_timer: float = 0.0
var activation_timer: float = 0.0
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
	dark_mode = player.dark_mode
	if ocean_view != null:
		ocean_view.dark_mode = dark_mode
	_spawn_world()
	_place_player_after_load()
	game_started = player.faction != ""
	if hud != null:
		hud.bind_game(self)
		if not game_started:
			hud.open_modal("faction")
	if camera != null:
		camera.global_position = player.global_position + CAMERA_OFFSET
		camera.reset_smoothing()
	_update_enemy_activation()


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
	quest_kills = {}
	var qk: Variant = data.get("quest_kills", {})
	if qk is Dictionary:
		for key in (qk as Dictionary).keys():
			quest_kills[String(key)] = int((qk as Dictionary)[key])
	completed_quests = []
	var cq: Variant = data.get("completed_quests", [])
	if cq is Array:
		for item in (cq as Array):
			completed_quests.append(String(item))


func save_game() -> void:
	if player == null:
		return
	var data: Dictionary = player.to_save_dict()
	data["quest_kills"] = quest_kills.duplicate(true)
	data["completed_quests"] = Array(completed_quests)
	data["saved_at"] = Time.get_unix_time_from_system()
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	kills_since_save = 0


func toggle_dark_mode() -> void:
	dark_mode = not dark_mode
	if player != null:
		player.dark_mode = dark_mode
	if ocean_view != null:
		ocean_view.dark_mode = dark_mode
	queue_redraw()
	save_game()


func choose_faction(faction: String) -> void:
	if faction != "Пират" and faction != "Дозорный":
		return
	if player == null:
		return
	player.faction = faction
	player.dark_mode = dark_mode
	game_started = true
	if hud != null:
		hud.close_modal()
		hud.toast("Фракция выбрана: %s. Добро пожаловать в SkySea!" % faction)
	if fx != null:
		fx.spawn_ring(player.global_position, Color("#8CCBFF"), 150.0, 0.6)
		fx.spawn_burst(player.global_position, Color("#CBE6FF"), 24, 260.0)
	save_game()


# ---------------------------------------------------------------------------
# Спавн мира
# ---------------------------------------------------------------------------

func _place_player_after_load() -> void:
	var spawn_island: Dictionary = WorldData.island_by_id("start")
	var spawn_pos: Vector2 = Vector2(-2600, 1460)
	if not spawn_island.is_empty():
		spawn_pos = _landing_point(spawn_island, Vector2(0.0, 70.0))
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
	var es: PackedScene = load("res://scenes/enemy.tscn") as PackedScene
	var e: Enemy = null
	if es != null:
		e = es.instantiate() as Enemy
	if e == null:
		e = Enemy.new()
	entities.add_child(e)
	var edata: Dictionary = data.duplicate(true)
	edata["boss"] = boss
	var kind: String = String(data.get("kind", "enemy"))
	var local: Vector2 = _enemy_local_pos(island, kind, index, boss)
	var center: Vector2 = island["pos"] as Vector2
	e.setup(self, edata, island, center + local)
	enemies.append(e)
	return e


func _enemy_local_pos(island: Dictionary, kind: String, index: int, boss: bool) -> Vector2:
	var seed_v: int = int(float(island.get("seed", 1.0)) * 100.0) * 131 + (kind.hash() % 9973) + index * 53
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = seed_v
	var radius: float = float(island.get("radius", 450.0))
	var center: Vector2 = island["pos"] as Vector2
	var dock_dir: Vector2 = WorldData.dock_direction(island)
	for attempt in range(36):
		var ang: float = r.randf_range(0.0, TAU)
		if boss and attempt == 0:
			ang = float(abs(kind.hash()) % 360) * PI / 180.0
		var frac: float = r.randf_range(0.56, 0.72) if boss else r.randf_range(0.30, 0.66)
		var p: Vector2 = Vector2(cos(ang), sin(ang)) * radius * frac
		# не спавним на причале и рядом с NPC
		if p.normalized().dot(dock_dir) > 0.86:
			continue
		var wp: Vector2 = center + p
		if not _is_solid_ground(wp):
			continue
		if _npc_min_dist(wp) < 105.0:
			continue
		return p
	# запасной вариант — ближайшая суша к центру
	for k in range(24):
		var a2: float = TAU * float(k) / 24.0 + float(seed_v % 7)
		var cand: Vector2 = Vector2(cos(a2), sin(a2)) * radius * 0.45
		if _is_solid_ground(center + cand) and _npc_min_dist(center + cand) > 80.0:
			return cand
	return Vector2(radius * 0.35, 0.0)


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
	match kind:
		"palm":
			return 11.0
		"pine":
			return 13.0
		"rock":
			return 26.0
		"column":
			return 15.0
		"volcano":
			return 52.0
		"coral":
			return 15.0
		_:
			return 0.0


func _blocked_in_island(local: Vector2, island: Dictionary) -> bool:
	var buildings: Array = island.get("buildings", []) as Array
	for bd in buildings:
		var b: Dictionary = bd as Dictionary
		var t: String = String(b.get("type", ""))
		if t == "gazebo":
			continue
		var bp: Vector2 = b.get("pos", Vector2.ZERO) as Vector2
		var bs: Vector2 = b.get("size", Vector2(120, 90)) as Vector2
		if t == "fountain":
			if local.distance_to(bp) < bs.x * 0.44:
				return true
		else:
			if absf(local.x - bp.x) < bs.x * 0.5 - 6.0 and absf(local.y - bp.y) < bs.y * 0.5 - 2.0:
				return true
	var props: Array = island.get("props", []) as Array
	for pd in props:
		var pr: Dictionary = pd as Dictionary
		var pt: String = String(pr.get("type", ""))
		var rad: float = _prop_radius(pt) * float(pr.get("scale", 1.0))
		if rad <= 0.0:
			continue
		var pp: Vector2 = pr.get("pos", Vector2.ZERO) as Vector2
		if local.distance_to(pp) < rad:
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
	var best: Vector2 = Vector2(-2600.0, 1460.0)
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
		return {"type": "leave_boat", "hint": "Высадка на берег"}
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
			best = {"type": "boat", "boat": boat, "hint": "Сесть в лодку: %s" % boat.display_name}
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
	if player.active_quest != "" and not WorldData.island_by_id(player.active_quest).is_empty():
		return player.active_quest
	return _nearest_island_id(player.global_position)


# ---------------------------------------------------------------------------
# Квесты, гача, магазины, техники, плоды
# ---------------------------------------------------------------------------

func quest_required(island_id: String) -> int:
	var island: Dictionary = WorldData.island_by_id(island_id)
	if island.is_empty():
		return 1
	var total: int = 0
	var reg: Array = island.get("enemies", []) as Array
	for ed in reg:
		total += int((ed as Dictionary).get("count", 1))
	var bosses: Array = island.get("bosses", []) as Array
	for bd in bosses:
		total += int((bd as Dictionary).get("count", 1))
	return maxi(1, total)


func take_quest(island_id: String) -> String:
	if player == null:
		return "Игрок не готов"
	var island: Dictionary = WorldData.island_by_id(island_id)
	if island.is_empty() or not island.has("quest"):
		return "Здесь нет квеста"
	if completed_quests.has(island_id):
		return "Квест уже выполнен"
	if player.active_quest == island_id:
		return "Квест уже активен"
	player.active_quest = island_id
	quest_kills[island_id] = 0
	if hud != null:
		hud.toast("Квест взят: %s" % String((island["quest"] as Dictionary).get("title", "")))
	save_game()
	return ""


func claim_quest(island_id: String) -> String:
	if player == null:
		return "Игрок не готов"
	if player.active_quest != island_id:
		return "Сначала возьмите квест"
	if completed_quests.has(island_id):
		return "Награда уже получена"
	var required: int = quest_required(island_id)
	var kills: int = int(quest_kills.get(island_id, 0))
	if kills < required:
		return "Цель не выполнена: %d из %d" % [kills, required]
	var island: Dictionary = WorldData.island_by_id(island_id)
	var lvl_min: int = int(island.get("level_min", 1))
	var coins_reward: int = 400 + lvl_min * 30
	var xp_reward: float = float(120 + lvl_min * 25)
	completed_quests.append(island_id)
	player.active_quest = ""
	quest_kills[island_id] = 0
	player.add_coins(coins_reward)
	player.gain_xp(xp_reward)
	if hud != null:
		hud.toast("Квест выполнен! +%d монет, +%d XP" % [coins_reward, int(round(xp_reward))])
	if fx != null:
		fx.spawn_ring(player.global_position, Color("#F2C14E"), 140.0, 0.6)
		fx.spawn_burst(player.global_position, Color("#FFE680"), 22, 260.0)
	save_game()
	return ""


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
	var coin_gain: int = (80 + enemy.level * 20) * (14 if enemy.is_boss else 1)
	var xp_gain: float = float((20 + enemy.level * 13) * (9 if enemy.is_boss else 1))
	if player != null:
		player.add_coins(coin_gain)
		player.gain_xp(xp_gain)
	if fx != null:
		fx.spawn_burst(enemy.global_position, enemy.base_color, 26 if enemy.is_boss else 12, 330.0 if enemy.is_boss else 210.0)
		fx.spawn_ring(enemy.global_position, enemy.base_color.lightened(0.35), 160.0 if enemy.is_boss else 85.0, 0.48)
		fx.spawn_damage(enemy.global_position + Vector2(0.0, -58.0), float(coin_gain), Color("#F2C14E"), enemy.is_boss)
	if enemy.is_boss and hud != null:
		hud.toast("Босс повержен: %s Lv.%d · +%d монет" % [enemy.display_name, enemy.level, coin_gain])
	if player != null and player.active_quest == enemy.island_id and not completed_quests.has(enemy.island_id):
		var kills: int = int(quest_kills.get(enemy.island_id, 0)) + 1
		quest_kills[enemy.island_id] = kills
		var req: int = quest_required(enemy.island_id)
		if hud != null:
			if kills >= req:
				hud.toast("Цель квеста выполнена! Вернитесь к квестодателю.")
			else:
				hud.toast("Квест «%s»: %d / %d" % [String((WorldData.island_by_id(enemy.island_id).get("quest", {}) as Dictionary).get("title", "")), kills, req])
	var rdata: Dictionary = {"kind": enemy.kind, "name": enemy.display_name, "level": enemy.level}
	respawn_queue.append({
		"time": world_time + KILL_RESPAWN_DELAY,
		"island_id": enemy.island_id,
		"data": rdata,
		"index": respawn_seq % 5,
		"boss": enemy.is_boss
	})
	respawn_seq += 1
	kills_since_save += 1
	if enemy.is_boss or kills_since_save >= 5 or kills_since_save >= quest_required(enemy.island_id):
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
	var dest: Vector2 = _landing_point(island, dir * r * 0.66)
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

func _process(delta: float) -> void:
	world_time += delta
	if player != null and camera != null:
		camera.global_position = player.global_position + CAMERA_OFFSET
	redraw_timer -= delta
	if redraw_timer <= 0.0:
		redraw_timer = 0.085
		queue_redraw()
	activation_timer -= delta
	if activation_timer <= 0.0:
		activation_timer = 0.35
		_update_enemy_activation()
	if game_started and not is_modal_open() and player != null:
		interaction_hint = String(_find_interaction().get("hint", ""))
	else:
		interaction_hint = ""


func _update_enemy_activation() -> void:
	if player == null:
		return
	var pp: Vector2 = player.global_position
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var near: bool = e.global_position.distance_to(pp) < ENEMY_ACTIVE_DIST
		if e.visible != near:
			e.visible = near
		if e.is_physics_processing() != near:
			e.set_physics_process(near)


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
	var i: int = frozen_patches.size() - 1
	while i >= 0:
		var patch: Dictionary = frozen_patches[i]
		patch["life"] = float(patch["life"]) - delta
		if float(patch["life"]) <= 0.0:
			frozen_patches.remove_at(i)
		else:
			frozen_patches[i] = patch
		i -= 1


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


# ---------------------------------------------------------------------------
# Процедурная отрисовка мира
# ---------------------------------------------------------------------------

func _draw_ellipse_poly(center: Vector2, rx: float, ry: float, color: Color, steps: int = 22) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _coast_points(island: Dictionary, scale_f: float, steps: int, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var c: Vector2 = (island["pos"] as Vector2) + offset
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		var rr: float = _coast_radius(island, a) * scale_f
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


func _draw() -> void:
	if islands_list.is_empty():
		return
	var view_center: Vector2 = player.global_position if player != null else Vector2.ZERO
	var vis: Vector2 = get_viewport_rect().size
	var zoom_v: float = camera.zoom.x if camera != null else 1.0
	var half: Vector2 = vis / maxf(zoom_v, 0.1) * 0.5 + Vector2(430.0, 430.0)
	var view_rect: Rect2 = Rect2(view_center - half, half * 2.0)
	for island in islands_list:
		var c: Vector2 = island["pos"] as Vector2
		var r: float = float(island.get("radius", 450.0)) * 1.22 + 260.0
		if c.x + r < view_rect.position.x or c.x - r > view_rect.end.x or c.y + r < view_rect.position.y or c.y - r > view_rect.end.y:
			continue
		_draw_island(island, view_rect)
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


func _draw_island(island: Dictionary, _view_rect: Rect2) -> void:
	var c: Vector2 = island["pos"] as Vector2
	var r: float = float(island.get("radius", 450.0))
	var seed_v: float = float(island.get("seed", 1.0))
	var biome: String = String(island.get("biome", "meadow"))
	var pal: Dictionary = WorldData.palette(dark_mode)
	var sand: Color = island.get("sand", Color("#E8D9A8")) as Color
	var sand_dark: Color = island.get("sand_dark", Color("#CDBD8E")) as Color
	var ground: Color = island.get("ground", Color("#79C97D")) as Color
	var ground_dark: Color = island.get("ground_dark", Color("#5DAE68")) as Color
	var ground_light: Color = island.get("ground_light", Color("#9AD99A")) as Color
	var wave: Color = pal["wave"] as Color
	var foam: Color = pal["foam"] as Color
	# Отмель и пенный прибой
	var hc1: Color = wave
	hc1.a = 0.16
	draw_colored_polygon(_coast_points(island, 1.21, 52), hc1)
	var hc2: Color = foam
	hc2.a = 0.26
	draw_colored_polygon(_coast_points(island, 1.115, 52), hc2)
	for k in range(6):
		var sa: float = float(k) * TAU / 6.0 + world_time * 0.12 + seed_v
		var sr: float = _coast_radius(island, sa) * 1.055
		var sp: Vector2 = c + Vector2(cos(sa), sin(sa)) * sr
		var surf: Color = foam
		surf.a = 0.42 + 0.2 * sin(world_time * 2.2 + float(k) * 1.7)
		_draw_ellipse_poly(sp, 26.0 + 8.0 * sin(world_time * 1.6 + float(k)), 9.0, surf, 12)
	# Песчаный берег и земля
	draw_colored_polygon(_coast_points(island, 1.0, 72), sand)
	draw_colored_polygon(_coast_points(island, 0.975, 64), sand_dark.lerp(sand, 0.55))
	draw_colored_polygon(_coast_points(island, 0.92, 64), ground_dark)
	draw_colored_polygon(_coast_points(island, 0.895, 64), ground)
	# Пятна биома
	var rl: RandomNumberGenerator = RandomNumberGenerator.new()
	rl.seed = int(seed_v * 1000.0) + 7
	for k in range(10):
		var a: float = rl.randf_range(0.0, TAU)
		var dist: float = rl.randf_range(0.06, 0.58) * r
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * dist
		var rx: float = rl.randf_range(0.10, 0.23) * r
		var ry: float = rx * rl.randf_range(0.5, 0.8)
		var col: Color = ground_light if k % 2 == 0 else ground_dark
		col.a = 0.42
		_draw_ellipse_poly(p, rx, ry, col, 18)
	match biome:
		"volcanic":
			for k in range(5):
				var la: float = float(k) * 1.31 + seed_v
				var lr: float = r * (0.22 + 0.08 * float(k % 3))
				var lp: Vector2 = c + Vector2(cos(la), sin(la)) * lr
				var lcol: Color = Color("#FF6A2B")
				lcol.a = 0.55 + 0.25 * sin(world_time * 3.0 + float(k))
				draw_line(lp, lp + Vector2(cos(la + 1.2), sin(la + 1.2)) * r * 0.16, lcol, 4.0, true)
				draw_line(lp, lp + Vector2(cos(la - 0.9), sin(la - 0.9)) * r * 0.11, lcol, 3.0, true)
		"winter":
			for k in range(6):
				var wa: float = float(k) * 1.05 + seed_v
				var wp: Vector2 = c + Vector2(cos(wa), sin(wa)) * r * 0.46
				_draw_ellipse_poly(wp, r * 0.16, r * 0.08, Color(1.0, 1.0, 1.0, 0.55), 16)
		"city", "fountain":
			var ring_col: Color = pal["card"] as Color
			ring_col.a = 0.22
			draw_arc(c, r * 0.34, 0.0, TAU, 48, ring_col, 16.0, true)
			draw_arc(c, r * 0.36, 0.0, TAU, 48, ring_col, 3.0, true)
			draw_arc(c, r * 0.58, 0.0, TAU, 56, ring_col, 12.0, true)
		"underwater":
			for k in range(9):
				var ba: float = float(k) * 0.7 + world_time * 0.2 + seed_v
				var br: float = r * (0.15 + 0.07 * float(k % 5))
				var bp: Vector2 = c + Vector2(cos(ba), sin(ba) * 0.6) * br
				draw_arc(bp, 8.0 + float(k % 3) * 3.0, 0.0, TAU, 12, Color(0.85, 0.97, 1.0, 0.45), 2.0, true)
		"colosseum":
			_draw_ellipse_poly(c + Vector2(0.0, 40.0), r * 0.5, r * 0.34, Color("#E7C79B"), 30)
		_:
			for k in range(14):
				var ga: float = rl.randf_range(0.0, TAU)
				var gp: Vector2 = c + Vector2(cos(ga), sin(ga)) * rl.randf_range(0.1, 0.7) * r
				draw_circle(gp, 3.0, ground_light.lightened(0.15))
	# Дорожка к причалу
	var dir: Vector2 = WorldData.dock_direction(island)
	var road_a: Vector2 = c + dir * r * 0.10
	var road_b: Vector2 = c + dir * r * 0.84
	var road_col: Color = ground_light.lightened(0.22)
	road_col.a = 0.55
	draw_line(road_a, road_b, road_col, 46.0, true)
	var road_col2: Color = sand.lightened(0.15)
	road_col2.a = 0.45
	draw_line(road_a, road_b, road_col2, 24.0, true)
	# Постройки
	var buildings: Array = island.get("buildings", []) as Array
	for bd in buildings:
		var b: Dictionary = bd as Dictionary
		var bp: Vector2 = b.get("pos", Vector2.ZERO) as Vector2
		_draw_building(c + bp, b, island, pal)
	# Растительность и декор
	var props: Array = island.get("props", []) as Array
	for pd in props:
		var pr: Dictionary = pd as Dictionary
		var pp: Vector2 = pr.get("pos", Vector2.ZERO) as Vector2
		_draw_prop(c + pp, pr, island, pal)
	# Причал
	_draw_dock(island, pal)
	# Название острова на воде у причала
	var label_pos: Vector2 = c + dir * (r + 240.0)
	var f: Font = ThemeDB.fallback_font
	var name_text: String = String(island.get("name", ""))
	var lvl_text: String = "Lv. %d–%d" % [int(island.get("level_min", 1)), int(island.get("level_max", 700))]
	var tw: float = maxf(f.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x, f.get_string_size(lvl_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x) + 30.0
	var lr2: Rect2 = Rect2(label_pos.x - tw * 0.5, label_pos.y - 26.0, tw, 46.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	var lbg: Color = pal["card"] as Color
	lbg.a = 0.86
	sb.bg_color = lbg
	sb.set_corner_radius_all(8)
	draw_style_box(sb, lr2)
	draw_string(f, Vector2(label_pos.x - tw * 0.5, label_pos.y - 7.0), name_text, HORIZONTAL_ALIGNMENT_CENTER, tw, 15, pal["text"] as Color)
	var lvl_col: Color = pal["active"] as Color
	if dark_mode:
		lvl_col = pal["accent"] as Color
	draw_string(f, Vector2(label_pos.x - tw * 0.5, label_pos.y + 11.0), lvl_text, HORIZONTAL_ALIGNMENT_CENTER, tw, 12, lvl_col)


func _draw_dock(island: Dictionary, _pal: Dictionary) -> void:
	var dir: Vector2 = WorldData.dock_direction(island)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var start: Vector2 = WorldData.dock_start(island) - dir * 28.0
	var end: Vector2 = WorldData.dock_end(island) + dir * 10.0
	var half_w: float = 24.0
	var wood: Color = Color("#B58B5C")
	var wood_dark: Color = Color("#8E6A44")
	var wood_light: Color = Color("#D6B183")
	var total: float = start.distance_to(end)
	var shadow_col: Color = _pal["shadow"] as Color
	draw_colored_polygon(PackedVector2Array([
		start + perp * (half_w + 5.0) + Vector2(5.0, 6.0), end + perp * (half_w + 5.0) + Vector2(5.0, 6.0),
		end - perp * (half_w + 5.0) + Vector2(5.0, 6.0), start - perp * (half_w + 5.0) + Vector2(5.0, 6.0)
	]), Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.5))
	draw_colored_polygon(PackedVector2Array([
		start + perp * half_w, end + perp * half_w, end - perp * half_w, start - perp * half_w
	]), wood_dark)
	var inset: float = 3.0
	draw_colored_polygon(PackedVector2Array([
		start + perp * (half_w - inset), end + perp * (half_w - inset),
		end - perp * (half_w - inset), start - perp * (half_w - inset)
	]), wood)
	var t: float = 14.0
	while t < total:
		var a: Vector2 = start + dir * t
		draw_line(a + perp * (half_w - inset), a - perp * (half_w - inset), wood_dark, 1.6, true)
		t += 22.0
	var hl: Color = wood_light
	hl.a = 0.6
	draw_line(start + perp * (half_w - 8.0), end + perp * (half_w - 8.0), hl, 2.0, true)
	for pt in [4.0, total * 0.45, total - 6.0]:
		var base: Vector2 = start + dir * float(pt)
		for side in [1.0, -1.0]:
			var post_pos: Vector2 = base + perp * (half_w + 3.0) * float(side)
			draw_circle(post_pos, 6.5, wood_dark)
			draw_circle(post_pos + Vector2(-1.2, -1.2), 4.0, wood_light)
	var rope_a: Vector2 = end + perp * (half_w + 5.0)
	var rope_b: Vector2 = end + dir * 16.0 - perp * 20.0
	draw_line(rope_a, rope_b, Color("#EBD9B4"), 2.5, true)
	draw_circle(rope_b, 4.0, wood_dark)


func _draw_house(origin: Vector2, w: float, h: float, wall: Color, wall_side: Color, roof: Color, with_awning: bool = false) -> void:
	var dark: Color = Color("#2C3A47")
	var glass: Color = Color("#8CCBFF")
	var door: Color = Color("#6E4B35")
	var bx: float = origin.x - w * 0.5
	var by: float = origin.y - h * 0.40
	var bw: float = w
	var bh: float = h * 0.82
	# стена и боковая тень
	draw_rect(Rect2(bx, by, bw, bh), wall)
	draw_rect(Rect2(bx, by + bh * 0.72, bw, bh * 0.28), wall_side)
	draw_rect(Rect2(bx + bw * 0.86, by, bw * 0.14, bh), Color(wall_side.r, wall_side.g, wall_side.b, 0.7))
	# крыша-трапеция
	var rcol: Color = roof
	var rlight: Color = roof.lightened(0.18)
	var rdark: Color = roof.darkened(0.2)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - w * 0.08, by + 6.0), Vector2(bx + bw + w * 0.08, by + 6.0),
		Vector2(bx + bw * 0.88, by - h * 0.26), Vector2(bx + bw * 0.12, by - h * 0.26)
	]), rcol)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx + bw * 0.12, by - h * 0.26), Vector2(bx + bw * 0.88, by - h * 0.26),
		Vector2(bx + bw * 0.78, by - h * 0.36), Vector2(bx + bw * 0.22, by - h * 0.36)
	]), rlight)
	draw_rect(Rect2(bx - w * 0.08, by + 2.0, bw + w * 0.16, 5.0), rdark)
	if with_awning:
		for k in range(6):
			var sx: float = bx + bw * float(k) / 6.0
			var scol: Color = rlight if k % 2 == 0 else Color("#F7F2E8")
			draw_rect(Rect2(sx, by + 8.0, bw / 6.0, h * 0.12), scol)
	# дверь и окна
	var dw: float = w * 0.15
	var dh: float = h * 0.30
	draw_rect(Rect2(origin.x - dw * 0.5, origin.y + h * 0.42 - dh, dw, dh), door)
	draw_circle(Vector2(origin.x + dw * 0.28, origin.y + h * 0.42 - dh * 0.45), 1.8, Color("#F2C14E"))
	var ww: float = w * 0.15
	var wh: float = h * 0.17
	for side in [-1.0, 1.0]:
		var wx: float = origin.x + float(side) * w * 0.29 - ww * 0.5
		var wy: float = origin.y + h * 0.10 - wh * 0.5
		draw_rect(Rect2(wx, wy, ww, wh), glass)
		draw_rect(Rect2(wx, wy, ww, 3.0), Color("#E8F4FF"))
		draw_line(Vector2(wx + ww * 0.5, wy), Vector2(wx + ww * 0.5, wy + wh), dark, 1.6, true)


func _draw_building(origin: Vector2, b: Dictionary, island: Dictionary, pal: Dictionary) -> void:
	var type: String = String(b.get("type", "house"))
	var size_v: Vector2 = b.get("size", Vector2(140, 100)) as Vector2
	var w: float = size_v.x
	var h: float = size_v.y
	var roof: Color = b.get("roof", island.get("roof", Color("#C95B4A"))) as Color
	var shadow_col: Color = pal["shadow"] as Color
	var wall: Color = Color("#F4EFE4")
	var wall_side: Color = Color("#DAD3C4")
	var glass: Color = Color("#8CCBFF")
	var dark: Color = Color("#2C3A47")
	var gold: Color = Color("#F2C14E")
	_draw_ellipse_poly(origin + Vector2(8.0, h * 0.30), w * 0.58, h * 0.28, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.5), 22)
	if type == "gazebo":
		var floor_col: Color = Color("#EAD9B7")
		_draw_ellipse_poly(origin + Vector2(0.0, h * 0.20), w * 0.46, h * 0.30, floor_col, 26)
		_draw_ellipse_poly(origin + Vector2(0.0, h * 0.18), w * 0.38, h * 0.23, Color("#D7BE94"), 24)
		for k in range(6):
			var a: float = TAU * float(k) / 6.0 + 0.3
			var col_pos: Vector2 = origin + Vector2(cos(a) * w * 0.40, h * 0.10 + sin(a) * h * 0.25)
			draw_rect(Rect2(col_pos.x - 7.0, col_pos.y - 56.0, 14.0, 56.0), Color("#E9DCC3"))
			draw_rect(Rect2(col_pos.x - 9.0, col_pos.y - 6.0, 18.0, 10.0), wall_side)
		var top: Vector2 = origin + Vector2(0.0, -h * 0.50)
		draw_colored_polygon(PackedVector2Array([
			top + Vector2(0.0, -h * 0.42), top + Vector2(w * 0.50, -h * 0.02),
			top + Vector2(w * 0.36, h * 0.16), top + Vector2(0.0, h * 0.22),
			top + Vector2(-w * 0.36, h * 0.16), top + Vector2(-w * 0.50, -h * 0.02)
		]), roof)
		draw_colored_polygon(PackedVector2Array([
			top + Vector2(0.0, -h * 0.42), top + Vector2(w * 0.22, -h * 0.14),
			top + Vector2(0.0, 0.0), top + Vector2(-w * 0.22, -h * 0.14)
		]), roof.lightened(0.22))
		draw_line(top + Vector2(0.0, -h * 0.42), top + Vector2(0.0, h * 0.22), roof.darkened(0.2), 3.0, true)
		draw_circle(top + Vector2(0.0, -h * 0.48), 8.0, gold)
	elif type == "fountain":
		var rw: float = w * 0.48
		var rh: float = h * 0.40
		_draw_ellipse_poly(origin + Vector2(0.0, 6.0), rw, rh, wall_side, 30)
		_draw_ellipse_poly(origin + Vector2(0.0, 0.0), rw * 0.94, rh * 0.90, wall, 30)
		_draw_ellipse_poly(origin + Vector2(0.0, 2.0), rw * 0.80, rh * 0.72, Color("#5FB6E8"), 28)
		_draw_ellipse_poly(origin + Vector2(0.0, 2.0), rw * 0.62, rh * 0.52, Color("#8CCBFF"), 26)
		for k in range(2):
			var rr: float = rw * (0.30 + 0.2 * float(k)) + 5.0 * sin(world_time * 2.0 + float(k))
			draw_arc(origin + Vector2(0.0, 2.0), rr, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.55), 2.0, true)
		draw_circle(origin + Vector2(0.0, -4.0), rw * 0.20, wall_side)
		draw_circle(origin + Vector2(0.0, -12.0), rw * 0.12, gold)
		for k in range(4):
			var ja: float = world_time * 2.4 + float(k) * 1.57
			draw_circle(origin + Vector2(cos(ja) * rw * 0.34, -18.0 + sin(ja) * 10.0), 4.5, Color(0.9, 0.97, 1.0, 0.8))
	elif type == "tower" or type == "watchtower":
		var tw: float = w * 0.74
		var th: float = h * 0.96
		draw_rect(Rect2(origin.x - tw * 0.5, origin.y - th * 0.42, tw, th), wall)
		draw_rect(Rect2(origin.x + tw * 0.18, origin.y - th * 0.42, tw * 0.32, th), wall_side)
		for k in range(4):
			var cx: float = origin.x - tw * 0.5 + tw * (float(k) + 0.15) / 4.0
			draw_rect(Rect2(cx, origin.y - th * 0.42 - 12.0, tw * 0.17, 14.0), wall)
		draw_rect(Rect2(origin.x - tw * 0.5, origin.y - th * 0.42 + 4.0, tw, 7.0), roof.darkened(0.2))
		for k in range(2):
			draw_rect(Rect2(origin.x - tw * 0.10, origin.y - th * 0.30 + float(k) * th * 0.26, tw * 0.20, th * 0.13), glass)
		draw_rect(Rect2(origin.x - tw * 0.16, origin.y + th * 0.44, tw * 0.32, th * 0.14), Color("#6E4B35"))
		# флаг
		draw_line(Vector2(origin.x, origin.y - th * 0.42 - 12.0), Vector2(origin.x, origin.y - th * 0.42 - 38.0), dark, 2.5, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x, origin.y - th * 0.42 - 38.0), Vector2(origin.x + 26.0, origin.y - th * 0.42 - 30.0),
			Vector2(origin.x, origin.y - th * 0.42 - 22.0)
		]), roof)
		if type == "watchtower":
			draw_circle(origin + Vector2(0.0, -th * 0.14), tw * 0.22, Color(gold.r, gold.g, gold.b, 0.35 + 0.2 * sin(world_time * 3.0)))
	elif type == "totem":
		var bw2: float = w * 0.34
		draw_rect(Rect2(origin.x - bw2 * 0.5, origin.y - h * 0.44, bw2, h * 0.90), Color("#9A6B3F"))
		draw_rect(Rect2(origin.x + bw2 * 0.08, origin.y - h * 0.44, bw2 * 0.42, h * 0.90), Color("#7E5530"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x - bw2 * 0.5, origin.y - h * 0.22), Vector2(origin.x - bw2 * 1.25, origin.y - h * 0.36),
			Vector2(origin.x - bw2 * 0.5, origin.y - h * 0.04)
		]), roof)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x + bw2 * 0.5, origin.y - h * 0.22), Vector2(origin.x + bw2 * 1.25, origin.y - h * 0.36),
			Vector2(origin.x + bw2 * 0.5, origin.y - h * 0.04)
		]), roof)
		for side in [-1.0, 1.0]:
			draw_circle(origin + Vector2(float(side) * bw2 * 0.22, -h * 0.30), bw2 * 0.14, Color("#FFF3D6"))
			draw_circle(origin + Vector2(float(side) * bw2 * 0.22, -h * 0.30), bw2 * 0.06, dark)
		draw_rect(Rect2(origin.x - bw2 * 0.26, origin.y - h * 0.16, bw2 * 0.52, 6.0), dark)
		draw_circle(origin + Vector2(0.0, -h * 0.46), bw2 * 0.30, gold)
	elif type == "temple":
		draw_rect(Rect2(origin.x - w * 0.48, origin.y + h * 0.30, w * 0.96, h * 0.12), wall_side)
		draw_rect(Rect2(origin.x - w * 0.42, origin.y + h * 0.20, w * 0.84, h * 0.12), wall)
		draw_rect(Rect2(origin.x - w * 0.36, origin.y - h * 0.24, w * 0.72, h * 0.46), wall_side)
		for k in range(4):
			var px: float = origin.x - w * 0.34 + w * 0.68 * float(k) / 3.0
			draw_rect(Rect2(px - 8.0, origin.y - h * 0.24, 16.0, h * 0.46), wall)
			draw_rect(Rect2(px - 11.0, origin.y - h * 0.28, 22.0, 8.0), wall_side)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x - w * 0.46, origin.y - h * 0.26), Vector2(origin.x + w * 0.46, origin.y - h * 0.26),
			Vector2(origin.x, origin.y - h * 0.56)
		]), roof)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x - w * 0.20, origin.y - h * 0.36), Vector2(origin.x + w * 0.20, origin.y - h * 0.36),
			Vector2(origin.x, origin.y - h * 0.54)
		]), roof.lightened(0.2))
		draw_circle(origin + Vector2(0.0, -h * 0.40), 6.0, gold)
	elif type == "palace":
		_draw_house(origin + Vector2(0.0, h * 0.10), w, h * 0.72, wall, wall_side, roof)
		_draw_ellipse_poly(origin + Vector2(0.0, -h * 0.46), w * 0.26, h * 0.30, roof, 26)
		_draw_ellipse_poly(origin + Vector2(0.0, -h * 0.52), w * 0.17, h * 0.20, roof.lightened(0.25), 22)
		draw_line(origin + Vector2(0.0, -h * 0.74), origin + Vector2(0.0, -h * 0.94), dark, 3.0, true)
		draw_colored_polygon(PackedVector2Array([
			origin + Vector2(0.0, -h * 0.94), origin + Vector2(30.0, -h * 0.86), origin + Vector2(0.0, -h * 0.78)
		]), gold)
		for side in [-1.0, 1.0]:
			_draw_ellipse_poly(origin + Vector2(float(side) * w * 0.40, -h * 0.30), w * 0.12, h * 0.22, roof.darkened(0.1), 20)
		for k in range(4):
			var px2: float = origin.x - w * 0.24 + w * 0.16 * float(k)
			draw_rect(Rect2(px2 - 6.0, origin.y + h * 0.02, 12.0, h * 0.30), wall_side)
	elif type == "market" or type == "shop":
		_draw_house(origin, w, h, wall, wall_side, roof, true)
		if type == "market":
			for k in range(3):
				var cx2: float = origin.x - w * 0.36 + w * 0.36 * float(k)
				draw_rect(Rect2(cx2 - 14.0, origin.y + h * 0.28, 28.0, 22.0), [Color("#D9782D"), Color("#4D9A6A"), Color("#C95B4A")][k] as Color)
				draw_rect(Rect2(cx2 - 14.0, origin.y + h * 0.28, 28.0, 5.0), wall_side)
	elif type == "fortress" or type == "prison":
		var fw: float = w * 0.86
		var fh: float = h * 0.74
		var fcol: Color = wall if type == "fortress" else Color("#C9CED4")
		var fside: Color = wall_side if type == "fortress" else Color("#A9B0B8")
		draw_rect(Rect2(origin.x - fw * 0.5, origin.y - fh * 0.44, fw, fh), fcol)
		draw_rect(Rect2(origin.x + fw * 0.28, origin.y - fh * 0.44, fw * 0.22, fh), fside)
		for k in range(7):
			var mx: float = origin.x - fw * 0.5 + fw * (float(k) + 0.1) / 6.6
			draw_rect(Rect2(mx, origin.y - fh * 0.44 - 13.0, fw * 0.085, 15.0), fcol)
		for side in [-1.0, 1.0]:
			var tx: float = origin.x + float(side) * fw * 0.44
			draw_rect(Rect2(tx - 20.0, origin.y - fh * 0.44 - 30.0, 40.0, fh * 1.26), fside)
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx - 26.0, origin.y - fh * 0.44 - 30.0), Vector2(tx + 26.0, origin.y - fh * 0.44 - 30.0),
				Vector2(tx, origin.y - fh * 0.44 - 62.0)
			]), roof)
			draw_rect(Rect2(tx - 5.0, origin.y - fh * 0.24, 10.0, 22.0), glass)
		draw_rect(Rect2(origin.x - fw * 0.12, origin.y + fh * 0.56 - fh * 0.36, fw * 0.24, fh * 0.36), Color("#3B4652"))
		if type == "prison":
			for k in range(5):
				var bx2: float = origin.x - fw * 0.30 + fw * 0.13 * float(k)
				draw_rect(Rect2(bx2, origin.y - fh * 0.18, 5.0, fh * 0.26), Color("#DDE3EA"))
			draw_rect(Rect2(origin.x - fw * 0.32, origin.y - fh * 0.22, fw * 0.64, 6.0), Color("#B8BEC6"))
		else:
			draw_circle(origin + Vector2(0.0, -fh * 0.20), 13.0, gold)
			draw_circle(origin + Vector2(0.0, -fh * 0.20), 6.0, roof)
	elif type == "arena":
		_draw_ellipse_poly(origin + Vector2(0.0, 6.0), w * 0.5, h * 0.50, roof.darkened(0.15), 34)
		_draw_ellipse_poly(origin + Vector2(0.0, -4.0), w * 0.48, h * 0.46, roof, 34)
		_draw_ellipse_poly(origin + Vector2(0.0, 2.0), w * 0.35, h * 0.32, Color("#E7C79B"), 30)
		_draw_ellipse_poly(origin + Vector2(0.0, 4.0), w * 0.27, h * 0.22, Color("#F1D6AF"), 28)
		for k in range(8):
			var aa: float = TAU * float(k) / 8.0
			draw_circle(origin + Vector2(cos(aa) * w * 0.42, sin(aa) * h * 0.38 - 12.0), 7.0, gold)
	elif type == "forge":
		_draw_house(origin, w, h, Color("#E6D7C8"), Color("#C9B7A6"), roof)
		draw_rect(Rect2(origin.x + w * 0.24, origin.y - h * 0.62, 22.0, h * 0.30), wall_side)
		draw_rect(Rect2(origin.x + w * 0.24 - 3.0, origin.y - h * 0.66, 28.0, 8.0), dark)
		var glow: Color = Color("#FF8A3D")
		glow.a = 0.45 + 0.2 * sin(world_time * 4.0)
		draw_circle(origin + Vector2(-w * 0.10, origin.y + h * 0.20), w * 0.14, glow)
		draw_circle(origin + Vector2(-w * 0.10, origin.y + h * 0.20), w * 0.07, Color("#FFD36E"))
	elif type == "dome":
		draw_rect(Rect2(origin.x - w * 0.40, origin.y - h * 0.06, w * 0.80, h * 0.44), wall)
		var dome_pts: PackedVector2Array = PackedVector2Array()
		for k in range(15):
			var da: float = PI + PI * float(k) / 14.0
			dome_pts.append(origin + Vector2(cos(da) * w * 0.38, -h * 0.06 + sin(da) * h * 0.40))
		draw_colored_polygon(dome_pts, roof)
		draw_arc(origin + Vector2(0.0, -h * 0.06), w * 0.30, PI + 0.3, TAU - 0.3, 14, roof.lightened(0.25), 6.0, true)
		for k in range(3):
			draw_circle(origin + Vector2(-w * 0.20 + w * 0.20 * float(k), origin.y + h * 0.12), 8.0, glass)
		draw_rect(Rect2(origin.x - w * 0.07, origin.y + h * 0.14, w * 0.14, h * 0.24), Color("#28435C"))
	elif type == "hut":
		_draw_ellipse_poly(origin + Vector2(0.0, h * 0.10), w * 0.42, h * 0.36, wall, 22)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x - w * 0.52, origin.y - h * 0.02), Vector2(origin.x + w * 0.52, origin.y - h * 0.02),
			Vector2(origin.x, origin.y - h * 0.66)
		]), roof)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x - w * 0.20, origin.y - h * 0.16), Vector2(origin.x + w * 0.20, origin.y - h * 0.16),
			Vector2(origin.x, origin.y - h * 0.64)
		]), roof.lightened(0.2))
		draw_rect(Rect2(origin.x - w * 0.09, origin.y + h * 0.14, w * 0.18, h * 0.32), Color("#5A3B28"))
		draw_circle(origin + Vector2(0.0, -h * 0.68), 5.0, gold)
	elif type == "sky_pavilion" or type == "shrine":
		if type == "shrine":
			for side in [-1.0, 1.0]:
				draw_rect(Rect2(origin.x + float(side) * w * 0.28 - 8.0, origin.y - h * 0.34, 16.0, h * 0.80), Color("#F1E8F8"))
			draw_rect(Rect2(origin.x - w * 0.44, origin.y - h * 0.44, w * 0.88, 14.0), roof)
			draw_colored_polygon(PackedVector2Array([
				Vector2(origin.x - w * 0.50, origin.y - h * 0.44), Vector2(origin.x + w * 0.50, origin.y - h * 0.44),
				Vector2(origin.x + w * 0.44, origin.y - h * 0.58), Vector2(origin.x - w * 0.44, origin.y - h * 0.58)
			]), roof.lightened(0.15))
			draw_rect(Rect2(origin.x - w * 0.34, origin.y - h * 0.30, w * 0.68, 8.0), roof.darkened(0.1))
		else:
			_draw_ellipse_poly(origin + Vector2(0.0, h * 0.22), w * 0.46, h * 0.26, Color("#EFE6FA"), 26)
			for k in range(4):
				var px3: float = origin.x - w * 0.32 + w * 0.64 * float(k) / 3.0
				draw_rect(Rect2(px3 - 7.0, origin.y - h * 0.20, 14.0, h * 0.44), Color("#F6F0FF"))
			draw_colored_polygon(PackedVector2Array([
				Vector2(origin.x - w * 0.54, origin.y - h * 0.18), Vector2(origin.x, origin.y - h * 0.62),
				Vector2(origin.x + w * 0.54, origin.y - h * 0.18), Vector2(origin.x, origin.y - h * 0.34)
			]), roof)
			draw_colored_polygon(PackedVector2Array([
				Vector2(origin.x - w * 0.30, origin.y - h * 0.34), Vector2(origin.x, origin.y - h * 0.60),
				Vector2(origin.x + w * 0.30, origin.y - h * 0.34), Vector2(origin.x, origin.y - h * 0.42)
			]), roof.lightened(0.25))
			draw_circle(origin + Vector2(0.0, -h * 0.66), 7.0, gold)
			for side in [-1.0, 1.0]:
				_draw_ellipse_poly(origin + Vector2(float(side) * w * 0.42, -h * 0.42 + 6.0 * sin(world_time * 2.0 + float(side))), 34.0, 12.0, Color(1.0, 1.0, 1.0, 0.55), 16)
	elif type == "barracks":
		_draw_house(origin, w, h, Color("#E3E0D6"), Color("#C6C3B8"), roof)
		draw_line(Vector2(origin.x - w * 0.36, origin.y - h * 0.18), Vector2(origin.x - w * 0.36, origin.y - h * 0.52), dark, 3.0, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x - w * 0.36, origin.y - h * 0.52), Vector2(origin.x - w * 0.36 + 30.0, origin.y - h * 0.44),
			Vector2(origin.x - w * 0.36, origin.y - h * 0.36)
		]), roof.lightened(0.2))
	elif type == "ice_keep":
		_draw_house(origin, w, h, Color("#EAF4FB"), Color("#C9DFEE"), roof)
		for k in range(5):
			var ix: float = origin.x - w * 0.36 + w * 0.18 * float(k)
			var ih: float = h * (0.26 + 0.12 * float(k % 3))
			draw_colored_polygon(PackedVector2Array([
				Vector2(ix - 12.0, origin.y - h * 0.30), Vector2(ix + 12.0, origin.y - h * 0.30),
				Vector2(ix, origin.y - h * 0.30 - ih)
			]), Color("#F6FCFF"))
			draw_line(Vector2(ix, origin.y - h * 0.30 - ih), Vector2(ix, origin.y - h * 0.30), Color("#B8DDF2"), 2.0, true)
	elif type == "tavern":
		_draw_house(origin, w, h, Color("#F4E7D3"), Color("#D9C7AC"), roof)
		draw_rect(Rect2(origin.x + w * 0.24, origin.y - h * 0.62, 24.0, h * 0.34), wall_side)
		draw_rect(Rect2(origin.x + w * 0.24 - 3.0, origin.y - h * 0.66, 30.0, 8.0), roof.darkened(0.2))
		draw_line(Vector2(origin.x + w * 0.44, origin.y - h * 0.08), Vector2(origin.x + w * 0.56, origin.y - h * 0.08), dark, 3.0, true)
		draw_circle(origin + Vector2(w * 0.56, origin.y - h * 0.02), 11.0, gold)
		draw_circle(origin + Vector2(w * 0.56, origin.y - h * 0.02), 5.0, roof)
	else:
		_draw_house(origin, w, h, wall, wall_side, roof)


func _prop_palm(origin: Vector2, sc: float, shadow_col: Color) -> void:
	_draw_ellipse_poly(origin + Vector2(6.0, 4.0), 34.0 * sc, 12.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.5), 16)
	var sway: float = sin(world_time * 1.4 + origin.x * 0.01) * 4.0
	var p0: Vector2 = origin
	var p1: Vector2 = origin + Vector2(-6.0 * sc, -40.0 * sc)
	var p2: Vector2 = origin + Vector2(4.0 * sc + sway, -78.0 * sc)
	draw_line(p0, p1, Color("#8B6B45"), 9.0 * sc, true)
	draw_line(p1, p2, Color("#9A7850"), 7.0 * sc, true)
	for k in range(2):
		var ly: float = float(k + 1) * 9.0 * sc
		draw_line(p0 + Vector2(-5.0 * sc, -ly), p0 + Vector2(5.0 * sc, -ly - 2.0 * sc), Color("#70532F"), 2.0 * sc, true)
	var leaf_dark: Color = Color("#2F8C58")
	var leaf_light: Color = Color("#52B36E")
	for k in range(6):
		var la: float = TAU * float(k) / 6.0 + 0.35
		var tip: Vector2 = p2 + Vector2(cos(la) * 40.0 * sc, sin(la) * 22.0 * sc + 8.0 * sc)
		var mid: Vector2 = p2 + Vector2(cos(la) * 22.0 * sc, sin(la) * 12.0 * sc - 12.0 * sc)
		_draw_ellipse_poly(mid, 14.0 * sc, 6.0 * sc, leaf_dark if k % 2 == 0 else leaf_light, 10)
		draw_line(p2, tip, leaf_dark, 2.5 * sc, true)
	_draw_ellipse_poly(p2, 11.0 * sc, 9.0 * sc, leaf_light, 12)
	draw_circle(p2 + Vector2(-6.0 * sc, 9.0 * sc), 4.0 * sc, Color("#7A5533"))
	draw_circle(p2 + Vector2(5.0 * sc, 10.0 * sc), 4.0 * sc, Color("#8A6240"))


func _prop_pine(origin: Vector2, sc: float, shadow_col: Color, snowy: bool) -> void:
	_draw_ellipse_poly(origin + Vector2(5.0, 4.0), 26.0 * sc, 10.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.5), 14)
	draw_rect(Rect2(origin.x - 5.0 * sc, origin.y - 14.0 * sc, 10.0 * sc, 18.0 * sc), Color("#6E4E34"))
	for k in range(3):
		var fk: float = float(k)
		var base_y: float = origin.y - (14.0 + fk * 26.0) * sc
		var half_w: float = (34.0 - fk * 7.0) * sc
		var top_y: float = base_y - 42.0 * sc
		var col: Color = Color("#2C7A5B").lightened(fk * 0.08)
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin.x - half_w, base_y), Vector2(origin.x + half_w, base_y), Vector2(origin.x, top_y)
		]), col)
		if snowy:
			draw_colored_polygon(PackedVector2Array([
				Vector2(origin.x - half_w * 0.52, base_y - 12.0 * sc), Vector2(origin.x + half_w * 0.52, base_y - 12.0 * sc),
				Vector2(origin.x, top_y - 2.0 * sc)
			]), Color(1.0, 1.0, 1.0, 0.88))


func _prop_rock(origin: Vector2, sc: float, shadow_col: Color) -> void:
	_draw_ellipse_poly(origin + Vector2(4.0, 8.0), 30.0 * sc, 11.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.5), 16)
	var base: Color = Color("#8E97A1")
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-26.0, 6.0) * sc, origin + Vector2(-19.0, -14.0) * sc, origin + Vector2(-4.0, -22.0) * sc,
		origin + Vector2(14.0, -17.0) * sc, origin + Vector2(25.0, -2.0) * sc, origin + Vector2(19.0, 9.0) * sc,
		origin + Vector2(-12.0, 10.0) * sc
	]), base)
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-16.0, -12.0) * sc, origin + Vector2(-4.0, -21.0) * sc, origin + Vector2(10.0, -16.0) * sc,
		origin + Vector2(-2.0, -8.0) * sc
	]), base.lightened(0.24))
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(4.0, -6.0) * sc, origin + Vector2(24.0, -2.0) * sc, origin + Vector2(18.0, 9.0) * sc,
		origin + Vector2(2.0, 8.0) * sc
	]), base.darkened(0.16))


func _prop_column(origin: Vector2, sc: float, shadow_col: Color) -> void:
	_draw_ellipse_poly(origin + Vector2(5.0, 6.0), 22.0 * sc, 9.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.5), 14)
	var stone: Color = Color("#EDE6D8")
	var stone_d: Color = Color("#C9C0AE")
	draw_rect(Rect2(origin.x - 17.0 * sc, origin.y - 2.0 * sc, 34.0 * sc, 10.0 * sc), stone_d)
	draw_rect(Rect2(origin.x - 11.0 * sc, origin.y - 70.0 * sc, 22.0 * sc, 70.0 * sc), stone)
	draw_rect(Rect2(origin.x + 3.0 * sc, origin.y - 70.0 * sc, 8.0 * sc, 70.0 * sc), stone_d)
	draw_line(Vector2(origin.x - 4.0 * sc, origin.y - 66.0 * sc), Vector2(origin.x - 4.0 * sc, origin.y - 6.0 * sc), stone_d, 2.0, true)
	draw_line(Vector2(origin.x - 8.0 * sc, origin.y - 66.0 * sc), Vector2(origin.x - 8.0 * sc, origin.y - 6.0 * sc), stone_d, 1.5, true)
	draw_rect(Rect2(origin.x - 16.0 * sc, origin.y - 80.0 * sc, 32.0 * sc, 12.0 * sc), stone)
	draw_rect(Rect2(origin.x - 18.0 * sc, origin.y - 84.0 * sc, 36.0 * sc, 6.0 * sc), stone_d)
	if sc > 1.0:
		draw_line(Vector2(origin.x - 14.0 * sc, origin.y - 84.0 * sc), Vector2(origin.x - 20.0 * sc, origin.y - 84.0 * sc), Color("#7BB5A0"), 6.0, true)
		draw_line(Vector2(origin.x + 14.0 * sc, origin.y - 84.0 * sc), Vector2(origin.x + 20.0 * sc, origin.y - 84.0 * sc), Color("#7BB5A0"), 6.0, true)


func _prop_volcano(origin: Vector2, sc: float, shadow_col: Color) -> void:
	_draw_ellipse_poly(origin + Vector2(10.0, 14.0), 82.0 * sc, 28.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.5), 22)
	var m: Color = Color("#4A3733")
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-78.0, 16.0) * sc, origin + Vector2(-30.0, -58.0) * sc, origin + Vector2(0.0, -70.0) * sc,
		origin + Vector2(30.0, -58.0) * sc, origin + Vector2(78.0, 16.0) * sc
	]), m)
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-8.0, -66.0) * sc, origin + Vector2(28.0, -58.0) * sc, origin + Vector2(70.0, 14.0) * sc,
		origin + Vector2(16.0, 14.0) * sc
	]), m.darkened(0.22))
	var glow: Color = Color("#FF6A2B")
	glow.a = 0.55 + 0.25 * sin(world_time * 3.2)
	_draw_ellipse_poly(origin + Vector2(-56.0, -84.0) * sc, 26.0 * sc, 14.0 * sc, Color(1.0, 0.45, 0.2, 0.22), 16)
	_draw_ellipse_poly(origin + Vector2(0.0, -66.0) * sc, 26.0 * sc, 9.0 * sc, glow, 18)
	_draw_ellipse_poly(origin + Vector2(0.0, -66.0) * sc, 14.0 * sc, 5.0 * sc, Color("#FFD36E"), 14)
	for k in range(3):
		var lx: float = (-18.0 + 18.0 * float(k)) * sc
		var ly: float = -62.0 * sc
		var pts: PackedVector2Array = PackedVector2Array([
			origin + Vector2(lx, ly), origin + Vector2(lx + (float(k) - 1.0) * 14.0 * sc, ly + 30.0 * sc),
			origin + Vector2(lx + (float(k) - 1.0) * 26.0 * sc, ly + 62.0 * sc)
		])
		draw_polyline(pts, Color(1.0, 0.45, 0.15, 0.85), 4.0 * sc, true)
	for k in range(3):
		var t2: float = fposmod(world_time * 0.35 + float(k) / 3.0, 1.0)
		var smoke: Color = Color(0.65, 0.62, 0.62, (1.0 - t2) * 0.4)
		_draw_ellipse_poly(origin + Vector2(-10.0 + sin(t2 * 5.0 + float(k)) * 16.0, -84.0 - t2 * 74.0) * sc, (10.0 + t2 * 16.0) * sc, (8.0 + t2 * 11.0) * sc, smoke, 12)


func _prop_coral(origin: Vector2, sc: float, shadow_col: Color) -> void:
	_draw_ellipse_poly(origin + Vector2(4.0, 5.0), 22.0 * sc, 8.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.45), 14)
	var cols: Array[Color] = [Color("#F26D85"), Color("#FF9A6B"), Color("#5FC7D8")]
	for k in range(3):
		var cc: Color = cols[k]
		var base: Vector2 = origin + Vector2((float(k) - 1.0) * 10.0 * sc, 0.0)
		var tip: Vector2 = base + Vector2((float(k) - 1.0) * 12.0 * sc, (-34.0 - float(k % 2) * 12.0) * sc)
		draw_line(base, tip, cc, 6.0 * sc, true)
		draw_circle(tip, 6.0 * sc, cc.lightened(0.2))
		for j in range(2):
			var sb: Vector2 = base.lerp(tip, 0.5 + float(j) * 0.25)
			var st: Vector2 = sb + Vector2((float(j) * 2.0 - 0.6) * 14.0 * sc * (1.0 if k != 1 else -1.0), -14.0 * sc)
			draw_line(sb, st, cc, 4.5 * sc, true)
			draw_circle(st, 4.5 * sc, cc.lightened(0.25))


func _draw_prop(origin: Vector2, pr: Dictionary, island: Dictionary, pal: Dictionary) -> void:
	var type: String = String(pr.get("type", "rock"))
	var sc: float = float(pr.get("scale", 1.0))
	var shadow_col: Color = pal["shadow"] as Color
	match type:
		"palm":
			_prop_palm(origin, sc, shadow_col)
		"pine":
			_prop_pine(origin, sc, shadow_col, String(island.get("biome", "")) == "winter")
		"column":
			_prop_column(origin, sc, shadow_col)
		"volcano":
			_prop_volcano(origin, sc, shadow_col)
		"coral":
			_prop_coral(origin, sc, shadow_col)
		_:
			_prop_rock(origin, sc, shadow_col)


func _draw_pickup(pk: Dictionary) -> void:
	var pos: Vector2 = pk["pos"] as Vector2
	var fid: String = String(pk["fruit_id"])
	var fd: Dictionary = FruitData.fruit(fid)
	if fd.is_empty():
		return
	var col: Color = fd.get("color", Color("#8CCBFF")) as Color
	var phase: float = pos.x * 0.013 + pos.y * 0.017
	var bob: float = sin(world_time * 3.0 + phase) * 4.0
	var pal: Dictionary = WorldData.palette(dark_mode)
	var sh: Color = pal["shadow"] as Color
	_draw_ellipse_poly(pos + Vector2(0.0, 17.0), 18.0, 7.0, Color(sh.r, sh.g, sh.b, sh.a * 0.6), 14)
	var glow: Color = col
	glow.a = 0.22 + 0.08 * sin(world_time * 4.0 + phase)
	draw_circle(pos + Vector2(0.0, -6.0 + bob), 30.0, glow)
	draw_circle(pos + Vector2(0.0, -6.0 + bob), 15.0, col)
	draw_circle(pos + Vector2(-5.0, -11.0 + bob), 5.0, col.lightened(0.5))
	draw_line(pos + Vector2(0.0, -19.0 + bob), pos + Vector2(7.0, -28.0 + bob), Color("#3E8E5A"), 3.0, true)
	_draw_ellipse_poly(pos + Vector2(11.0, -27.0 + bob), 7.0, 3.5, Color("#52B36E"), 10)
	var label: String = String(fd.get("name", "Плод"))
	var f: Font = ThemeDB.fallback_font
	var tw: float = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x + 18.0
	var box_rect: Rect2 = Rect2(pos.x - tw * 0.5, pos.y - 66.0 + bob, tw, 22.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["card"] as Color
	sb.set_corner_radius_all(8)
	draw_style_box(sb, box_rect)
	draw_string(f, Vector2(box_rect.position.x, box_rect.position.y + 15.0), label, HORIZONTAL_ALIGNMENT_CENTER, tw, 12, pal["text"] as Color)


