class_name SkySeaMain
extends Node2D

## Sable Fruits — единый бесшовный океан Первого моря: мир, бой, лодки, NPC, сохранение.

const SAVE_PATH := "user://save.json"
const AUTOSAVE_INTERVAL := 45.0
const ENEMY_NEAR_DIST := 920.0
const ENEMY_ACTIVE_DIST := 1380.0
const ENEMY_LOD_INTERVAL := 0.30
const ISLAND_VISIBLE_DIST := 2400.0
const ISLAND_FADE_FULL_DIST := 1850.0
const ISLAND_HIDE_DIST := 2560.0
const DECOR_ON_DIST := 1180.0
const DECOR_OFF_DIST := 1260.0
const SUMMON_SLEEP_DIST := 1260.0
const ICE_BASE_COL := Color(0.839216, 0.956863, 1.0, 1.0)
const ICE_CORE_COL := Color(0.956863, 0.988235, 1.0, 1.0)
const ICE_CRACK_COL := Color(0.498039, 0.796078, 0.913725, 1.0)
const KILL_RESPAWN_DELAY := 25.0
const CAMERA_OFFSET := Vector2(0.0, -26.0)
const SPAWN_CLEAR_DIST := 260.0
const HINT_UPDATE_INTERVAL := 1.0 / 12.0
const ZOOM_MIN := 0.55
const ZOOM_MAX := 2.35
const DEFAULT_ZOOM := 0.92
const DIALOGUE_ZOOM_MULT := 1.18
const DIALOGUE_BLEND_TIME := 0.35
const DIALOGUE_LEAVE_DIST := 190.0
const NPC_INTERACT_DIST := 138.0
const BOAT_INTERACT_DIST := 175.0
const PICKUP_INTERACT_DIST := 96.0

@onready var ocean_view: OceanView = $OceanLayer/Ocean
@onready var camera: Camera2D = $Camera2D
@onready var world_layer: Node2D = $World
@onready var entities: Node2D = $Entities
@onready var fx: VfxManager = $Fx
@onready var hud: GameHud = $HudLayer/Hud

var accounts: AccountManager = null
var net: NetManager = null
var player: Player
var enemies: Array[Enemy] = []
var npcs: Array[Npc] = []
var boats: Array[Boat] = []
var island_views: Array[IslandView] = []
var _vis_islands: Array[IslandView] = []
var _prewarm_queue: Array[IslandView] = []
var _prewarm_index: int = 0
var _pal_cache: Dictionary = {}
var _prev_player_pos: Vector2 = Vector2.ZERO
# Быстрый кэш геометрии суши/построек/мирных зон (строится один раз на старте).
var _isl_pos: PackedVector2Array = PackedVector2Array()
var _isl_rad: PackedFloat32Array = PackedFloat32Array()
var _isl_seed: PackedFloat32Array = PackedFloat32Array()
var _isl_solid: Array = []
var _isl_index_by_id: Dictionary = {}
var _safe_flat: PackedFloat32Array = PackedFloat32Array()
var _last_land_idx: int = 0
var _peace_memo_tick: int = -1
var _peace_memo_pos: Vector2 = Vector2.ZERO
var _peace_memo_val: bool = false
var compass_island_id: String = ""
var _compass_level: int = 1
var pickups: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
# --- Дракон (Восток): отложенные события навыков и канал удержания Z ---
var dragon_fx: Array[Dictionary] = []
var dragon_channel: Dictionary = {}
var _dragon_jet_accum: float = 0.0
var _dragon_jet_fx_accum: float = 0.0
const DRAGON_COL_OUTLINE := Color("#2A0B0C")
const DRAGON_COL_BODY := Color("#D93A1E")
const DRAGON_COL_HI := Color("#FF7A2E")
const DRAGON_COL_CORE := Color("#FFE066")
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
var _hitstop_until_ms: int = 0
var interaction_hint: String = ""
var world_time: float = 0.0
var _save_pending: bool = false
var _save_wait: float = 0.0
var autosave_timer: float = AUTOSAVE_INTERVAL
var redraw_timer: float = 0.0
var activation_timer: float = 0.0
var hint_timer: float = 0.0
var respawn_seq: int = 0
var kills_since_save: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# --- Камера / зум / кинематографичный диалог ---
var user_zoom: float = DEFAULT_ZOOM
var target_zoom: float = DEFAULT_ZOOM
var _cam_blend: float = 0.0
var _cam_blend_target: float = 0.0
var _pinch_touches: Dictionary = {}
var _pinch_last_dist: float = 0.0
var dialogue_open: bool = false
var dialogue_npc: Npc = null
var dialogue_role: String = ""
var dialogue_island: String = ""
var dialogue_name: String = ""
var dialogue_line_index: int = 0
var dialogue_line: String = ""

# --- Мировой прицел способностей ---
var aim_preview: AimPreview = null
var _pickup_sb: StyleBoxFlat = null
var _pickup_tw_cache: Dictionary = {}
var _ellipse_buf: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	rng.randomize()
	islands_list = WorldData.islands()
	_build_fast_world_cache()
	accounts = AccountManager.new()
	accounts.name = "Accounts"
	add_child(accounts)
	accounts.auto_login()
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
	_prev_player_pos = player.global_position
	game_started = false
	_compass_level = player.level
	_refresh_compass_target(false)
	aim_preview = AimPreview.new()
	add_child(aim_preview)
	net = NetManager.new()
	net.name = "Net"
	add_child(net)
	net.setup(self)
	if saved.get("net", {}) is Dictionary:
		net.apply_save_dict(saved.get("net", {}) as Dictionary)
	if _apply_ghastly_grant():
		save_game()
	_pal_cache = WorldData.palette()
	_pickup_sb = StyleBoxFlat.new()
	_pickup_sb.bg_color = _pal_cache["card"] as Color
	_pickup_sb.set_corner_radius_all(8)
	user_zoom = DEFAULT_ZOOM
	target_zoom = DEFAULT_ZOOM
	if hud != null:
		hud.bind_game(self)
		if accounts != null and accounts.is_logged_in():
			hud.open_modal("menu")
		else:
			hud.open_modal("auth")
	if camera != null:
		camera.ignore_rotation = false
		camera.position_smoothing_enabled = false
		camera.process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
		# Камера ведётся в _process по интерполированной позиции игрока (без тикового дрожания).
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		camera.rotation = 0.0
		camera.zoom = Vector2(user_zoom, user_zoom)
		camera.global_position = player.global_position + CAMERA_OFFSET
	_update_enemy_activation()


## Глобальный ввод камеры: pinch двумя пальцами по миру и колесо мыши.
func _input(event: InputEvent) -> void:
	if hud != null and (hud.is_modal_open() or not game_started):
		return
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			var over_ui: bool = hud != null and hud.is_touch_ui_point(te.position)
			if not over_ui:
				_pinch_touches[te.index] = te.position
				if _pinch_touches.size() >= 2:
					_pinch_last_dist = _pinch_current_dist()
		else:
			_pinch_touches.erase(te.index)
			if _pinch_touches.size() < 2:
				_pinch_last_dist = 0.0
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		if _pinch_touches.has(de.index):
			_pinch_touches[de.index] = de.position
			if _pinch_touches.size() >= 2:
				var dist: float = _pinch_current_dist()
				if _pinch_last_dist > 1.0 and dist > 1.0:
					var factor: float = dist / _pinch_last_dist
					target_zoom = clampf(target_zoom * factor, ZOOM_MIN, ZOOM_MAX)
					user_zoom = target_zoom
				_pinch_last_dist = dist
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				target_zoom = clampf(target_zoom * 1.08, ZOOM_MIN, ZOOM_MAX)
				user_zoom = target_zoom
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				target_zoom = clampf(target_zoom / 1.08, ZOOM_MIN, ZOOM_MAX)
				user_zoom = target_zoom


func _pinch_current_dist() -> float:
	var keys: Array = _pinch_touches.keys()
	if keys.size() < 2:
		return 0.0
	var a: Vector2 = _pinch_touches[keys[0]] as Vector2
	var b: Vector2 = _pinch_touches[keys[1]] as Vector2
	return a.distance_to(b)


func _build_island_views() -> void:
	island_views.clear()
	_vis_islands.clear()
	_prewarm_queue.clear()
	_prewarm_index = 0
	var parent: Node = world_layer if world_layer != null else self
	for island in islands_list:
		var iv: IslandView = IslandView.new()
		parent.add_child(iv)
		iv.position = island.get("pos", Vector2.ZERO) as Vector2
		iv.visible = false
		iv.modulate.a = 0.0
		iv.pending_island = island
		island_views.append(iv)
		_prewarm_queue.append(iv)


# ---------------------------------------------------------------------------
# Сохранение и загрузка
# ---------------------------------------------------------------------------

func _save_path() -> String:
	if accounts != null and accounts.is_logged_in():
		return accounts.save_path()
	return ""


func _load_save() -> Dictionary:
	if accounts != null and accounts.is_logged_in():
		return accounts.load_save_dict(accounts.active_username())
	var path: String = _save_path()
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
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


func _is_ghastly_account() -> bool:
	if accounts == null or not accounts.is_logged_in():
		return false
	return AccountManager.clean_username(accounts.active_username()) == "ghastly"


## Полный набор для аккаунта ghastly: все плоды, все мечи, все техники и лодки,
## максимальное мастерство (все навыки открыты). Идемпотентно; обычные аккаунты не трогает.
func _apply_ghastly_grant() -> bool:
	if player == null or not _is_ghastly_account():
		return false
	var changed: bool = false
	var fruit_defs: Dictionary = FruitData.fruits()
	var fruit_ids: Array[String] = []
	for fk in fruit_defs.keys():
		fruit_ids.append(String(fk))
	fruit_ids.sort()
	# Съеденный плод: сохраняем текущий, а если пусто — сразу Дракон (Восток).
	if player.eaten_fruit_id == "" or not fruit_defs.has(player.eaten_fruit_id):
		var pick_fruit: String = Player.DRAGON_ID if fruit_defs.has(Player.DRAGON_ID) else (fruit_ids[0] if not fruit_ids.is_empty() else "")
		if pick_fruit != "":
			player.set_current_fruit(pick_fruit)
			changed = true
	var possessed: Dictionary = {}
	if player.eaten_fruit_id != "":
		possessed[player.eaten_fruit_id] = true
	if player.held_fruit_id != "":
		possessed[player.held_fruit_id] = true
	for inv_fid in player.fruit_inventory:
		var inv_s: String = String(inv_fid)
		if inv_s != "":
			possessed[inv_s] = true
	for fid in fruit_ids:
		if possessed.has(fid):
			continue
		if player.held_fruit_id == "":
			player.held_fruit_id = fid
		else:
			player.fruit_inventory.append(fid)
		possessed[fid] = true
		changed = true
	# Мастерство всех плодов выше максимального порога (70 у Дракона).
	for fid in fruit_ids:
		if player.get_fruit_mastery(fid) < 70.0:
			player.fruit_mastery[fid] = 70.0
			changed = true
	# Все мечи и максимальное мастерство мечей (100).
	var sword_ids: Array[String] = []
	for sk in SwordData.swords().keys():
		sword_ids.append(String(sk))
	sword_ids.sort()
	for sid in sword_ids:
		if not player.owned_swords.has(sid):
			player.owned_swords.append(sid)
			changed = true
	if player.equipped_sword == "" and not sword_ids.is_empty():
		var eq_pick: String = "spirit_blade" if sword_ids.has("spirit_blade") else String(sword_ids[0])
		player.equipped_sword = eq_pick
		changed = true
	if player.sword_mastery < 100.0:
		player.sword_mastery = 100.0
		changed = true
	# Все техники и все лодки.
	for tech in ["air_jump", "aura", "instinct"]:
		if not bool(player.techniques.get(tech, false)):
			player.techniques[tech] = true
			changed = true
	for boat_info in Boat.all_types():
		var boat_id: String = String(boat_info.get("id", ""))
		if boat_id != "" and not player.owned_boats.has(boat_id):
			player.owned_boats.append(boat_id)
			changed = true
	if player.weapon_level < 10:
		player.weapon_level = 10
		changed = true
	if player != null and is_instance_valid(player):
		player.queue_redraw()
	return changed


## Отложенное сохранение: серия кастов/атак/посадок не пишет диск на каждом действии.
## Таймер сбрасывается на каждый запрос — диск пишется один раз после затишья.
func request_save() -> void:
	_save_pending = true
	_save_wait = 0.0


func save_game() -> void:
	_save_pending = false
	_save_wait = 0.0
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
	if net != null:
		data["net"] = net.to_save_dict()
	if accounts != null and accounts.is_logged_in():
		accounts.write_save_dict(accounts.active_username(), data)
		kills_since_save = 0
		return
	var path: String = _save_path()
	if path == "":
		return
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.flush()
	f.close()
	kills_since_save = 0


func choose_hero(hero_id: String) -> void:
	if player == null:
		return
	var norm: String = Player.normalize_hero(hero_id)
	var was_started: bool = game_started
	var changed: bool = player.selected_hero != norm
	player.set_selected_hero(norm)
	# Фракция не привязана к герою: игра начинается после выбора фракции.
	if was_started and changed:
		_respawn_world_enemies()
	else:
		_remove_aligned_enemies()
	if hud != null:
		hud.close_modal()
		hud.toast("Герой: %s." % Player.hero_display_name(norm))
	if fx != null:
		fx.spawn_ring(player.global_position, player.hero_accent_color(), 150.0, 0.6)
		fx.spawn_burst(player.global_position, player.hero_trail_color(), 24, 260.0)
		fx.spawn_afterimage_pair(player.global_position, player.facing, player.hero_trail_color(), 34.0)
	save_game()


func switch_hero(hero_id: String) -> void:
	choose_hero(hero_id)


func choose_faction(faction_name: String) -> void:
	if player == null:
		return
	if faction_name != "Пират" and faction_name != "Дозорный":
		return
	player.faction = faction_name
	# Накопленные Баунти/Честь не стираются, герой не меняется.
	_remove_aligned_enemies()
	save_game()
	if hud != null:
		hud.queue_redraw()
		hud.toast("Фракция: %s" % ("Пираты · растёт Баунти" if faction_name == "Пират" else "Моряки · растёт Честь"))


# ---------------------------------------------------------------------------
# Аккаунты, главное меню, загрузка
# ---------------------------------------------------------------------------

func _reset_player_for_account(saved: Dictionary) -> void:
	if player != null and is_instance_valid(player):
		player.queue_free()
	player = null
	var pscene: PackedScene = load("res://scenes/player.tscn") as PackedScene
	if pscene != null:
		player = pscene.instantiate() as Player
	if player == null:
		player = Player.new()
	player.game = self
	entities.add_child(player)
	game_started = false
	completed_quests = []
	active_quest_id = ""
	active_quest_island = ""
	active_quest_offer = {}
	quest_progress = 0
	quest_target = 0
	if not saved.is_empty():
		player.apply_save_dict(saved)
		_restore_extra(saved)
	else:
		player.coins = 300
	_place_player_after_load()
	_compass_level = player.level
	_refresh_compass_target(false)
	if net != null:
		net.apply_save_dict({})
		var nd: Variant = saved.get("net", {})
		if nd is Dictionary:
			net.apply_save_dict(nd as Dictionary)
		net._spawn_rivals()
	if fx != null and player != null:
		fx.spawn_ring(player.global_position, player.hero_accent_color(), 150.0, 0.5)
	# Игра начинается после выбора фракции; finish_loading() поставит game_started = true.
	game_started = false
	if _apply_ghastly_grant():
		save_game()


func on_account_authenticated() -> void:
	var saved: Dictionary = _load_save()
	_reset_player_for_account(saved)
	if camera != null and player != null:
		camera.global_position = player.global_position + CAMERA_OFFSET
		camera.reset_smoothing()
	if hud != null:
		hud.close_modal()
		var nick: String = accounts.active_nick() if accounts != null else ""
		if nick != "":
			hud.toast("Аккаунт: %s" % nick)
		hud.open_modal("menu")


func menu_play() -> void:
	if hud != null:
		hud.open_modal("loading")


func finish_loading() -> void:
	if hud == null:
		return
	game_started = true
	hud.close_modal()
	if player != null:
		_compass_level = player.level
		_refresh_compass_target(false)
	hud.toast("Вперёд, к приключениям!")
	if net != null:
		net.auto_connect_world()


func menu_open_room() -> void:
	# Комнаты удалены — единый общий мир. Ничего не открываем.
	pass


func menu_open_settings() -> void:
	if hud != null:
		hud.open_modal("settings")


func menu_telegram() -> void:
	OS.shell_open("https://t.me/ghastlyy02")


func menu_switch_account() -> void:
	save_game()
	if accounts != null:
		accounts.logout()
	game_started = false
	if net != null:
		net.disconnect_game()
	if hud != null:
		hud.open_modal("auth")


func toggle_pvp() -> void:
	if net != null:
		net.toggle_player_pvp()
	if hud != null:
		hud.queue_redraw()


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
	player.reset_physics_interpolation()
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


## Предрасчёт геометрии всех островов: плоские массивы коллизий и мировых мирных зон.
## Убирает перебор словарей/построек при каждом шаге игрока, врагов и соперников.
func _build_fast_world_cache() -> void:
	var n: int = islands_list.size()
	_isl_pos.resize(n)
	_isl_rad.resize(n)
	_isl_seed.resize(n)
	_isl_solid.resize(n)
	_isl_index_by_id.clear()
	_safe_flat = PackedFloat32Array()
	for i in range(n):
		var isl: Dictionary = islands_list[i]
		_isl_index_by_id[String(isl.get("id", ""))] = i
		var c: Vector2 = isl.get("pos", Vector2.ZERO) as Vector2
		_isl_pos[i] = c
		_isl_rad[i] = float(isl.get("radius", 450.0))
		_isl_seed[i] = float(isl.get("seed", 1.0))
		for zd in (isl.get("safe_zones", []) as Array):
			var z: Dictionary = zd as Dictionary
			var zp: Vector2 = c + (z.get("pos", Vector2.ZERO) as Vector2)
			_safe_flat.append(zp.x)
			_safe_flat.append(zp.y)
			_safe_flat.append(float(z.get("radius", 0.0)))
		var boxes: PackedFloat32Array = PackedFloat32Array()
		var circles: PackedFloat32Array = PackedFloat32Array()
		for bd in (isl.get("buildings", []) as Array):
			var b: Dictionary = bd as Dictionary
			var t: String = String(b.get("type", ""))
			if t == "gazebo":
				continue
			var bp: Vector2 = b.get("pos", Vector2.ZERO) as Vector2
			var bs: Vector2 = b.get("size", Vector2(120, 90)) as Vector2
			if t == "fountain":
				circles.append(bp.x)
				circles.append(bp.y)
				circles.append(bs.x * 0.44)
			else:
				boxes.append(bp.x)
				boxes.append(bp.y)
				boxes.append(bs.x * 0.5 - 6.0)
				boxes.append(bs.y * 0.5 - 2.0)
		for pd in (isl.get("props", []) as Array):
			var pr: Dictionary = pd as Dictionary
			var rad: float = WorldData.prop_radius(String(pr.get("type", ""))) * float(pr.get("scale", 1.0))
			if rad <= 0.0:
				continue
			var pp: Vector2 = pr.get("pos", Vector2.ZERO) as Vector2
			circles.append(pp.x)
			circles.append(pp.y)
			circles.append(rad)
		_isl_solid[i] = {"boxes": boxes, "circles": circles}
	_last_land_idx = 0
	_peace_memo_tick = -1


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


func _in_coast_i(pos: Vector2, i: int) -> bool:
	var d: Vector2 = pos - _isl_pos[i]
	var r: float = _isl_rad[i]
	var lim: float = r * 1.2
	if absf(d.x) > lim or absf(d.y) > lim:
		return false
	var d2: float = d.x * d.x + d.y * d.y
	if d2 > lim * lim:
		return false
	if d2 < 1.0:
		return true
	var ang: float = atan2(d.y, d.x)
	var s: float = _isl_seed[i]
	var wob: float = 1.0 + 0.055 * sin(ang * 3.0 + s) + 0.04 * sin(ang * 5.0 - s * 1.7) + 0.022 * sin(ang * 9.0 + s * 0.7)
	var cr: float = r * wob
	return d2 <= cr * cr


func _blocked_idx(local: Vector2, i: int) -> bool:
	var sc: Dictionary = _isl_solid[i] as Dictionary
	var boxes: PackedFloat32Array = sc["boxes"] as PackedFloat32Array
	var lx: float = local.x
	var ly: float = local.y
	var k: int = 0
	var nb: int = boxes.size()
	while k < nb:
		if absf(lx - boxes[k]) < boxes[k + 2] and absf(ly - boxes[k + 1]) < boxes[k + 3]:
			return true
		k += 4
	var circles: PackedFloat32Array = sc["circles"] as PackedFloat32Array
	k = 0
	var nc: int = circles.size()
	while k < nc:
		var dx: float = lx - circles[k]
		var dy: float = ly - circles[k + 1]
		var rr: float = circles[k + 2]
		if dx * dx + dy * dy < rr * rr:
			return true
		k += 3
	return false


func _prop_radius(kind: String) -> float:
	return WorldData.prop_radius(kind)


func _blocked_in_island(local: Vector2, island: Dictionary) -> bool:
	var iid: String = String(island.get("id", ""))
	var i: int = int(_isl_index_by_id.get(iid, -1))
	if i >= 0:
		return _blocked_idx(local, i)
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
## Плоский массив кругов + мемо на физический такт (враги спрашивают одну и ту же точку).
func is_peaceful_world(wp: Vector2) -> bool:
	var ptick: int = Engine.get_physics_frames()
	if ptick == _peace_memo_tick and wp == _peace_memo_pos:
		return _peace_memo_val
	var res: bool = false
	var k: int = 0
	var n: int = _safe_flat.size()
	var wx: float = wp.x
	var wy: float = wp.y
	while k < n:
		var dx: float = wx - _safe_flat[k]
		var dy: float = wy - _safe_flat[k + 1]
		var rr: float = _safe_flat[k + 2]
		if dx * dx + dy * dy <= rr * rr:
			res = true
			break
		k += 3
	_peace_memo_tick = ptick
	_peace_memo_pos = wp
	_peace_memo_val = res
	return res


func _is_solid_ground(pos: Vector2) -> bool:
	var i: int = 0
	var n: int = _isl_pos.size()
	while i < n:
		if _in_coast_i(pos, i):
			_last_land_idx = i
			return not _blocked_idx(pos - _isl_pos[i], i)
		i += 1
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
	var n: int = _isl_pos.size()
	var li: int = _last_land_idx
	if li >= 0 and li < n and _in_coast_i(pos, li):
		if not _blocked_idx(pos - _isl_pos[li], li):
			return true
		return false
	var i: int = 0
	while i < n:
		if i != li and _in_coast_i(pos, i):
			_last_land_idx = i
			return not _blocked_idx(pos - _isl_pos[i], i)
		i += 1
	var px: float = pos.x
	var py: float = pos.y
	i = 0
	while i < n:
		var rr: float = _isl_rad[i] + 210.0
		var c: Vector2 = _isl_pos[i]
		var ddx: float = px - c.x
		var ddy: float = py - c.y
		if ddx * ddx + ddy * ddy <= rr * rr:
			if _on_dock(pos, islands_list[i]):
				return true
		i += 1
	for patch in frozen_patches:
		var pp: Vector2 = patch["pos"] as Vector2
		var rad: float = float(patch["radius"])
		if pp.distance_squared_to(pos) <= rad * rad:
			return true
	return false


func is_modal_open() -> bool:
	return hud != null and hud.is_modal_open()


## Игрок с плодом или в полёте может входить в любую точку (в т.ч. воду),
## поэтому проверка суши для него вообще не нужна — экономим вызовы is_on_land.
func can_player_enter(pos: Vector2) -> bool:
	if player != null and (player.is_flying() or (player.has_fruit() and not player.in_boat)):
		return true
	return is_on_land(pos)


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
	# Перерисовку ведёт _process (10 Гц, пока есть патчи), лишний redraw здесь не нужен.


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
	if player == null or dialogue_open:
		return {}
	if player.in_boat:
		return {"type": "leave_boat", "hint": "Сойти на берег"}
	var ppos: Vector2 = player.global_position
	var best: Dictionary = {}
	var npc_best_d2: float = NPC_INTERACT_DIST * NPC_INTERACT_DIST
	for npc in npcs:
		if not is_instance_valid(npc):
			continue
		var nd2: float = npc.global_position.distance_squared_to(ppos)
		if nd2 < npc_best_d2:
			npc_best_d2 = nd2
			best = {"type": "npc", "npc": npc, "hint": "Говорить: %s" % npc.display_name}
	var boat_best_d2: float = BOAT_INTERACT_DIST * BOAT_INTERACT_DIST
	for boat in boats:
		if not is_instance_valid(boat) or boat.boarded:
			continue
		var bd2: float = boat.global_position.distance_squared_to(ppos)
		if bd2 < boat_best_d2:
			boat_best_d2 = bd2
			best = {"type": "boat", "boat": boat, "hint": "Сесть в лодку"}
	var pickup_best_d2: float = PICKUP_INTERACT_DIST * PICKUP_INTERACT_DIST
	for i in range(pickups.size()):
		var pk: Dictionary = pickups[i]
		var pd2: float = (pk["pos"] as Vector2).distance_squared_to(ppos)
		if pd2 < pickup_best_d2:
			pickup_best_d2 = pd2
			best = {"type": "pickup", "index": i, "hint": "Подобрать: %s" % FruitData.fruit_name(String(pk["fruit_id"]))}
	return best


func try_interact() -> void:
	if player == null or hud == null or hud.is_modal_open() or not game_started or dialogue_open:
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
	if npc == null or player == null:
		return
	if hud != null and hud.is_modal_open():
		return
	begin_dialogue(npc)


func begin_dialogue(npc: Npc) -> void:
	if npc == null or player == null or not game_started:
		return
	if hud != null and hud.is_modal_open():
		return
	if dialogue_open and dialogue_npc == npc:
		return
	dialogue_open = true
	dialogue_npc = npc
	dialogue_role = npc.role
	dialogue_island = npc.island_id
	dialogue_name = npc.display_name
	dialogue_line_index = 0
	dialogue_line = _dialogue_line_for(dialogue_role, 0)
	_cam_blend_target = 1.0
	if aim_preview != null:
		aim_preview.clear_aim()
	if hud != null:
		hud.on_dialogue_opened()
	queue_redraw()


func end_dialogue() -> void:
	if not dialogue_open:
		return
	dialogue_open = false
	dialogue_npc = null
	dialogue_role = ""
	dialogue_island = ""
	dialogue_name = ""
	dialogue_line_index = 0
	dialogue_line = ""
	_cam_blend_target = 0.0
	if aim_preview != null:
		aim_preview.clear_aim()
	if hud != null:
		hud.on_dialogue_closed()
	queue_redraw()


func _dialogue_lines_for(role: String) -> Array:
	match role:
		"boat":
			return [
				"Лодки у причала всегда готовы. Выбирай корпус по душе и отправляйся в море.",
				"Скорость важна в бою, а прочность — в шторм. Не забудь проверить свой выбор.",
				"Новая лодка сразу появится у этого острова. Возвращайся, когда накопишь монет."
			]
		"fruit_spinner":
			return [
				"Барабан редкостей любит смелых! Один оборот — и в твоих руках новый плод.",
				"Обычные, необычные, редкие и легендарные — каждый плод хранит три техники Z, X и C.",
				"Съешь плод сразу или положи в сумку: физический плод можно хранить только один."
			]
		"sword_dealer":
			return [
				"Клинок должен продолжать руку. Смотри, что есть в моём арсенале сегодня.",
				"У каждого меча свой характер и два навыка. Выбирай под свой стиль боя.",
				"Говорят, с Громовержца падает особый боевой шест. Но и у меня он тоже найдётся."
			]
		"technique_teacher":
			return [
				"Сила приходит к тому, кто умеет её направлять. Аура, Инстинкт, Воздушный прыжок — выбирай.",
				"Аура усиливает плоды, Инстинкт даёт рывки и уклонение, а прыжок поднимает над землёй.",
				"Изученные техники можно включать и выключать в меню «Техники»."
			]
		"weapon_merchant":
			return [
				"Заточка делает меч острее и быстрее. Каждый следующий уровень стоит дороже.",
				"Если раны дают о себе знать, я быстро поставлю тебя на ноги за скромную плату.",
				"Хороший клинок — надёжный спутник в любом плавании."
			]
		"fruit_merchant":
			return [
				"Свежие плоды с самого моря! Каждый даёт свою стихию и три уникальных навыка.",
				"Купленный плод отправится в сумку, а если она занята — в сундук.",
				"Попробуй ледяной трезубец: быстрое комбо и лёд под ногами."
			]
		"home_point":
			return [
				"Здесь пульсирует тёплый свет Первого моря. Это твой дом, куда можно вернуться.",
				"Активируй точку дома, и после поражения ты снова окажешься у этого фонтана.",
				"Рядом с домом всегда спокойно. Восстанови силы и продолжай путь."
			]
		"arena":
			return [
				"Арена ждёт смельчаков! Гладиаторы уже разминаются у ворот.",
				"Побеждай противников и возвращайся за наградой — испытание можно повторить.",
				"Слава достаётся тому, кто не боится выйти на песок."
			]
		"recruiter":
			return [
				"На Первом море всегда нужны верные моряки и смелые пираты.",
				"Выбери фракцию: Пираты растут в Баунти, Моряки — в Чести. Решение можно будет изменить у меня позже.",
				"Твои накопления не сгорят при смене фракции — только флаг над палубой меняется."
			]
		_:
			return [
				"Рад видеть тебя на этом острове. Осмотрись, здесь всегда найдётся дело.",
				"Местные жители говорят, что в глубине острова неспокойно. Будь начеку.",
				"Возьми задание в журнале — награда не заставит себя ждать."
			]


func _dialogue_line_for(role: String, index: int) -> String:
	var lines: Array = _dialogue_lines_for(role)
	if lines.is_empty():
		return "..."
	return String(lines[posmod(index, lines.size())])


func dialogue_role_name() -> String:
	match dialogue_role:
		"boat":
			return "Торговец лодок"
		"fruit_spinner":
			return "Крутильщик плодов"
		"sword_dealer":
			return "Дилер мечей"
		"technique_teacher":
			return "Учитель техник"
		"weapon_merchant":
			return "Торговец оружием"
		"fruit_merchant":
			return "Торговец плодами"
		"home_point":
			return "Точка дома"
		"arena":
			return "Распорядитель арены"
		"recruiter":
			return "Вербовщик флота"
		_:
			return "Квестодатель"


func dialogue_has_shop() -> bool:
	return dialogue_role in ["boat", "fruit_spinner", "sword_dealer", "technique_teacher", "weapon_merchant", "fruit_merchant"]


func dialogue_has_quest() -> bool:
	return dialogue_role == "quest" or dialogue_role == "arena"


## 1–2 живые реплики текущего диалога.
func dialogue_live_lines() -> Array[String]:
	var out: Array[String] = []
	if dialogue_line != "":
		out.append(dialogue_line)
	var lines: Array = _dialogue_lines_for(dialogue_role)
	if not lines.is_empty() and out.size() < 2:
		var extra: String = String(lines[posmod(dialogue_line_index + 1, lines.size())])
		if out.is_empty() or extra != out[0]:
			out.append(extra)
	return out


## Прямые варианты ответа NPC вместо кнопок «Магазин»/«Квесты».
func dialogue_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if player == null:
		return out
	match dialogue_role:
		"boat":
			for info in Boat.all_types():
				var tid: String = String(info.get("id", "sloop"))
				var bname: String = String(info.get("name", "Лодка"))
				var price: int = int(info.get("price", 0))
				if player.owned_boats.has(tid):
					out.append({"id": "boat:" + tid, "label": "Вызвать · %s" % bname})
				else:
					out.append({"id": "boat:" + tid, "label": "%s · %s мон." % [bname, _fmt(price)]})
		"fruit_spinner":
			out.append({"id": "spin", "label": "Крутить плод · %s мон." % _fmt(gacha_cost())})
		"sword_dealer":
			var stock: Array[String] = SwordData.dealer_stock(dialogue_island)
			for sid in stock:
				var sd: Dictionary = SwordData.sword(sid)
				if sd.is_empty():
					continue
				var sname: String = String(sd.get("name", "Меч"))
				if player.owned_swords.has(sid):
					out.append({"id": "equip:" + sid, "label": "%s · %s" % [sname, "в руках" if player.equipped_sword == sid else "взять"]})
				else:
					out.append({"id": "sword:" + sid, "label": "%s · %s мон." % [sname, _fmt(int(sd.get("price", 0)))]})
		"technique_teacher":
			for tech in ["aura", "instinct", "air_jump"]:
				if bool(player.techniques.get(tech, false)):
					if tech == "aura" or tech == "instinct":
						var on_now: bool = player.aura_active if tech == "aura" else player.instinct_active
						out.append({"id": "tech:" + tech, "label": "%s · %s" % [_technique_name(tech), "вкл" if on_now else "выкл"]})
				else:
					out.append({"id": "learn:" + tech, "label": "Изучить %s · %s мон." % [_technique_name(tech), _fmt(_technique_price(tech))]})
		"weapon_merchant":
			if player.weapon_level < 10:
				out.append({"id": "upgrade", "label": "Заточить меч +%d · %s мон." % [player.weapon_level + 1, _fmt(weapon_upgrade_cost())]})
			if player.hp < player.max_hp - 0.5:
				out.append({"id": "heal", "label": "Лечение · 80 мон."})
		"fruit_merchant":
			var ids: Array[String] = []
			for key in FruitData.fruits().keys():
				ids.append(String(key))
			ids.sort()
			var shown: int = 0
			for fid in ids:
				if shown >= 4:
					break
				var fd: Dictionary = FruitData.fruit(fid)
				if fd.is_empty():
					continue
				out.append({"id": "fruit:" + fid, "label": "%s · %s мон." % [String(fd.get("name", "Плод")), _fmt(fruit_price(fid))]})
				shown += 1
			out.append({"id": "fruits", "label": "Все плоды"})
		"home_point":
			out.append({"id": "home", "label": "Сделать точку дома"})
		"recruiter":
			if player.faction == "Пират":
				out.append({"id": "faction:Пират", "label": "Пираты · Баунти (текущая)"})
				out.append({"id": "faction:Дозорный", "label": "Моряки · Честь"})
			elif player.faction == "Дозорный":
				out.append({"id": "faction:Пират", "label": "Пираты · Баунти"})
				out.append({"id": "faction:Дозорный", "label": "Моряки · Честь (текущая)"})
			else:
				out.append({"id": "faction:Пират", "label": "Пираты · растёт Баунти"})
				out.append({"id": "faction:Дозорный", "label": "Моряки · растёт Честь"})
		_:
			var offers: Array[Dictionary] = quest_offers(dialogue_island)
			if not offers.is_empty():
				var off0: Dictionary = offers[0]
				var lvl_txt: String = "Lv.%d" % int(off0.get("level", 1))
				out.append({"id": "quest", "label": "Квест (%s): %s" % [lvl_txt, String(off0.get("title", "Квест"))]})
			else:
				var isl_d: Dictionary = WorldData.island_by_id(dialogue_island)
				var need_d: int = maxi(1, int(isl_d.get("level_min", 1)))
				out.append({"id": "quest", "label": "Квесты · откроются на Lv.%d" % need_d})
	return out


func _fmt(n: int) -> String:
	var neg: bool = n < 0
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3, 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" + out) if neg else out


func _dialogue_reply(text: String) -> void:
	dialogue_line = text
	if hud != null:
		hud.queue_redraw()


func dialogue_action(action: String) -> void:
	if not dialogue_open:
		return
	match action:
		"talk":
			dialogue_line_index += 1
			dialogue_line = _dialogue_line_for(dialogue_role, dialogue_line_index)
			if hud != null:
				hud.queue_redraw()
		"leave":
			end_dialogue()
		"quest":
			var q_island: String = dialogue_island
			var q_name: String = dialogue_name
			end_dialogue()
			if hud != null:
				hud.open_modal("quest", q_island, q_name)
		"shop":
			var s_role: String = dialogue_role
			var s_island: String = dialogue_island
			var s_name: String = dialogue_name
			end_dialogue()
			if hud != null:
				hud.open_npc_modal(s_role, s_island, s_name)
		"fruits":
			var f_island: String = dialogue_island
			var f_name: String = dialogue_name
			end_dialogue()
			if hud != null:
				hud.open_modal("fruit_shop", f_island, f_name)
		"home":
			_apply_home_point_action()
		"spin":
			var res: Dictionary = perform_gacha_spin()
			if res.is_empty():
				var now: float = Time.get_unix_time_from_system()
				if player != null and now < player.gacha_ready_at:
					_dialogue_reply("Барабан остывает: осталось %d с." % int(ceil(player.gacha_ready_at - now)))
				else:
					_dialogue_reply("Нужно %s монет для оборота барабана." % _fmt(gacha_cost()))
			else:
				var rfid: String = String(res.get("id", ""))
				var rname: String = FruitData.fruit_name(rfid)
				var where: String = grant_fruit_item(rfid, true)
				_dialogue_reply("Выпал плод: %s — %s!" % [rname, "в сумку [4]" if where == "held" else "в тайник"])
				if fx != null and player != null:
					fx.spawn_ring(player.global_position, Color("#F2C14E"), 130.0, 0.5)
					fx.spawn_burst(player.global_position, Color("#FFE680"), 18, 230.0)
		"upgrade":
			var err_u: String = buy_weapon_upgrade()
			_dialogue_reply(err_u if err_u != "" else "Меч заточен до +%d." % player.weapon_level)
		"heal":
			var err_h: String = buy_heal()
			_dialogue_reply(err_h if err_h != "" else "Раны затянулись — здоровье полное.")
		_:
			if action.begins_with("faction:"):
				var target_fac: String = action.trim_prefix("faction:")
				if target_fac == "Пират" or target_fac == "Дозорный":
					# Смена фракции у вербовщика: накопленные Баунти/Честь и герой сохраняются.
					player.faction = target_fac
					_remove_aligned_enemies()
					save_game()
					var ui_name: String = "Пираты" if target_fac == "Пират" else "Моряки"
					_dialogue_reply("Фракция выбрана: %s. %s" % [ui_name, "Растёт Баунти." if target_fac == "Пират" else "Растёт Честь."])
					if hud != null:
						hud.queue_redraw()
			elif action.begins_with("boat:"):
				var bid: String = action.trim_prefix("boat:")
				var was_owned: bool = player != null and player.owned_boats.has(bid)
				var err_b: String = request_boat(dialogue_island, bid)
				if err_b != "":
					_dialogue_reply(err_b)
				else:
					var bname: String = String(Boat.type_info(bid).get("name", "Лодка"))
					_dialogue_reply("Лодка у причала: %s%s." % [bname, "" if was_owned else " — куплена"])
			elif action.begins_with("sword:"):
				var sid: String = action.trim_prefix("sword:")
				var err_s: String = buy_sword(sid)
				_dialogue_reply(err_s if err_s != "" else "%s отправлен в «Вещи» → «Мечи»." % SwordData.sword_name(sid))
			elif action.begins_with("equip:"):
				var sid_eq: String = action.trim_prefix("equip:")
				var err_e: String = equip_sword(sid_eq)
				_dialogue_reply(err_e if err_e != "" else "В руках: %s." % SwordData.sword_name(sid_eq))
			elif action.begins_with("fruit:"):
				var fid: String = action.trim_prefix("fruit:")
				var err_f: String = buy_fruit(fid)
				_dialogue_reply(err_f if err_f != "" else "Куплен плод: %s." % FruitData.fruit_name(fid))
			elif action.begins_with("learn:"):
				var tech: String = action.trim_prefix("learn:")
				var err_t: String = learn_technique(tech)
				_dialogue_reply(err_t if err_t != "" else "Изучено: %s." % _technique_name(tech))
			elif action.begins_with("tech:"):
				var tech_t: String = action.trim_prefix("tech:")
				if toggle_technique(tech_t) and player != null:
					var is_on: bool = player.aura_active if tech_t == "aura" else player.instinct_active
					_dialogue_reply("%s: %s." % [_technique_name(tech_t), "включено" if is_on else "выключено"])
				else:
					_dialogue_reply("Техника недоступна.")
			else:
				pass


func _apply_home_point_action() -> void:
	if player == null or dialogue_npc == null or not is_instance_valid(dialogue_npc):
		return
	var npc: Npc = dialogue_npc
	var hp: Vector2 = _landing_point(WorldData.island_by_id(npc.island_id), (npc.global_position - _island_center(npc.island_id)) + Vector2(0.0, 58.0))
	player.set_home_point(npc.island_id, hp)
	player.heal_full()
	if hud != null:
		hud.toast("Точка дома установлена: %s" % String(WorldData.island_by_id(npc.island_id).get("name", "Центральный город")))
	if fx != null:
		fx.spawn_ring(npc.global_position, Color("#8CCBFF"), 150.0, 0.55)
		fx.spawn_burst(npc.global_position, Color("#CBE6FF"), 20, 220.0)
	dialogue_line = "Точка дома установлена. Теперь ты всегда сможешь вернуться сюда."
	if hud != null:
		hud.queue_redraw()
	save_game()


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
	var was_held_empty: bool = player.held_fruit_id == ""
	grant_fruit_item(fid, false)
	if hud != null:
		if was_held_empty:
			hud.toast("Подобран плод: %s (в сумку — слот [4])" % FruitData.fruit_name(fid))
		else:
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
		var by_id: Dictionary = WorldData.island_by_id(compass_island_id)
		if not by_id.is_empty():
			return by_id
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
	# Доступность квестов привязана к минимальному уровню острова (например, остров
	# с 30 уровня открывает задания сразу на 30), а не к максимальному уровню врагов.
	var need_lv: int = maxi(1, int(island.get("level_min", 1)))
	if player != null and player.level < need_lv:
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
	# Страховка: у квестодателя всегда есть хотя бы одно задание.
	if out.is_empty():
		for off2 in all_offers:
			out.append(off2)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("level", 1)) < int(b.get("level", 1)))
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
	grant_fruit_item(fruit_id, true)
	save_game()
	return ""


## Правило 1 физического плода: пустая сумка получает плод, иначе он уходит в сундук.
func grant_fruit_item(fruit_id: String, announce: bool = true) -> String:
	if player == null:
		return ""
	if fruit_id == "" or FruitData.fruit(fruit_id).is_empty():
		return ""
	var prev_kind: String = player.active_kind()
	var prev_id: String = player.active_id()
	var into_bag: bool = player.held_fruit_id == ""
	if into_bag:
		player.held_fruit_id = fruit_id
		if prev_kind != "":
			player.revalidate_active_slot(prev_kind, prev_id)
	else:
		player.fruit_inventory.append(fruit_id)
	if announce and hud != null:
		if into_bag:
			hud.toast("Получен плод: %s (в сумку — слот [4])" % FruitData.fruit_name(fruit_id))
		else:
			hud.toast("Получен плод: %s (в сундук)" % FruitData.fruit_name(fruit_id))
	return "held" if into_bag else "storage"


func _consume_fruit(fid: String) -> void:
	if player == null or fid == "":
		return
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


func eat_fruit_from_storage(index: int) -> bool:
	if player == null:
		return false
	if index < 0 or index >= player.fruit_inventory.size():
		return false
	var fid: String = player.fruit_inventory[index]
	player.fruit_inventory.remove_at(index)
	_consume_fruit(fid)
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


func drop_held_fruit() -> bool:
	if player == null or player.held_fruit_id == "":
		return false
	var prev_kind: String = player.active_kind()
	var prev_id: String = player.active_id()
	var fid: String = player.held_fruit_id
	player.held_fruit_id = ""
	if prev_kind != "":
		player.revalidate_active_slot(prev_kind, prev_id)
	_drop_fruit_at_player(fid)
	save_game()
	return true


func eat_held_fruit() -> bool:
	if player == null or player.held_fruit_id == "":
		return false
	var prev_kind: String = player.active_kind()
	var prev_id: String = player.active_id()
	var fid: String = player.held_fruit_id
	player.held_fruit_id = ""
	if prev_kind != "":
		player.revalidate_active_slot(prev_kind, prev_id)
	_consume_fruit(fid)
	return true


func store_held_fruit() -> bool:
	if player == null or player.held_fruit_id == "":
		return false
	var prev_kind: String = player.active_kind()
	var prev_id: String = player.active_id()
	var fid: String = player.held_fruit_id
	player.held_fruit_id = ""
	if prev_kind != "":
		player.revalidate_active_slot(prev_kind, prev_id)
	player.fruit_inventory.append(fid)
	if hud != null:
		hud.toast("Плод убран в сундук: %s" % FruitData.fruit_name(fid))
	save_game()
	return true


func store_fruit_id(fruit_id: String) -> bool:
	if player == null or fruit_id == "":
		return false
	if player.held_fruit_id == fruit_id:
		return store_held_fruit()
	if player.fruit_inventory.has(fruit_id):
		save_game()
		return true
	return false


func drop_fruit_id(fruit_id: String) -> bool:
	if player == null:
		return false
	if player.held_fruit_id == fruit_id:
		return drop_held_fruit()
	var idx: int = player.fruit_inventory.find(fruit_id)
	if idx < 0:
		return false
	return drop_fruit_from_storage(idx)


func _drop_fruit_at_player(fid: String) -> void:
	if player == null:
		return
	var pos: Vector2 = player.global_position + player.facing * 42.0
	if not _is_solid_ground(pos):
		var nid: String = _nearest_island_id(player.global_position)
		pos = _landing_point(WorldData.island_by_id(nid), pos - _island_center(nid))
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
	if player.held_fruit_id == fruit_id:
		return eat_held_fruit()
	var idx: int = player.fruit_inventory.find(fruit_id)
	if idx < 0:
		return false
	return eat_fruit_from_storage(idx)


func buy_sword(sword_id: String) -> String:
	if player == null:
		return "Игрок не готов"
	var sdata: Dictionary = SwordData.sword(sword_id)
	if sdata.is_empty():
		return "Неизвестный меч"
	if player.owned_swords.has(sword_id):
		return "Этот меч уже куплен"
	var price: int = int(sdata.get("price", 0))
	if player.coins < price:
		return "Не хватает монет: нужно %s" % str(price)
	player.coins -= price
	player.owned_swords.append(sword_id)
	# Покупка не экипирует меч насильно: он попадает в «Вещи» -> «Мечи».
	if hud != null:
		hud.toast("Куплен меч: %s (в Вещи → Мечи)" % String(sdata.get("name", "Меч")))
	if fx != null:
		var scol: Color = sdata.get("color", Color("#E8F4FF")) as Color
		fx.spawn_ring(player.global_position, scol, 120.0, 0.48)
		fx.spawn_burst(player.global_position, scol.lightened(0.2), 16, 220.0)
	player.queue_redraw()
	save_game()
	return ""


func equip_sword(sword_id: String) -> String:
	if player == null:
		return "Игрок не готов"
	if not player.owned_swords.has(sword_id):
		return "Сначала купите меч"
	var sdata: Dictionary = SwordData.sword(sword_id)
	if sdata.is_empty():
		return "Неизвестный меч"
	var prev_kind: String = player.active_kind()
	var prev_id: String = player.active_id()
	if player.equipped_sword != sword_id:
		player.equipped_sword = sword_id
		if hud != null:
			hud.toast("Экипирован меч: %s" % String(sdata.get("name", "Меч")))
	# Индекс слота пересчитывается: активный меч остаётся активным, а при снятом выборе
	# экипировка меча включает его слот; прочие активные слоты сохраняют свой предмет.
	if prev_kind == "sword":
		player.revalidate_active_slot("sword", sword_id)
	elif prev_kind != "":
		player.revalidate_active_slot(prev_kind, prev_id)
	elif player.has_sword():
		player.select_slot(player.find_slot("sword", sword_id))
	player.queue_redraw()
	save_game()
	return ""


## Снять экипированный меч (активный слот меча сбрасывается в -1).
func unequip_sword() -> void:
	if player == null:
		return
	var prev_kind: String = player.active_kind()
	var prev_id: String = player.active_id()
	player.equipped_sword = ""
	if prev_kind == "sword":
		player.select_slot(Player.SLOT_NONE)
	elif prev_kind != "":
		player.revalidate_active_slot(prev_kind, prev_id)
	if hud != null:
		hud.toast("Меч снят")
	player.queue_redraw()
	save_game()


## Переложить плод из тайника в физическую сумку [4], если она пуста.
func take_fruit_to_bag(index: int) -> bool:
	if player == null:
		return false
	if index < 0 or index >= player.fruit_inventory.size():
		return false
	if player.held_fruit_id != "":
		if hud != null:
			hud.toast("Сумка [4] занята — сначала уберите плод в тайник или съешьте")
		return false
	var prev_kind: String = player.active_kind()
	var prev_id: String = player.active_id()
	var fid: String = player.fruit_inventory[index]
	player.fruit_inventory.remove_at(index)
	player.held_fruit_id = fid
	if prev_kind != "":
		player.revalidate_active_slot(prev_kind, prev_id)
	if hud != null:
		hud.toast("Плод в сумке [4]: %s" % FruitData.fruit_name(fid))
	save_game()
	return true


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
	if enemy.kind == "thunderer" and player != null and not player.owned_swords.has("bo_staff"):
		# С Громовержца выпадает Боевой шест: в инвентарь, без насильной экипировки.
		player.owned_swords.append("bo_staff")
		if hud != null:
			hud.toast("Выпал меч: Боевой шест! (в Вещи → Мечи)")
		if fx != null:
			fx.spawn_ring(enemy.global_position, Color("#FFE680"), 170.0, 0.6)
			fx.spawn_burst(enemy.global_position, Color("#FFE680"), 24, 300.0)
		player.queue_redraw()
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
		kills_since_save = 0
		request_save()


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
	player.reset_physics_interpolation()
	player.velocity = Vector2.ZERO
	player.water_knockback = 0.0
	player.invuln_timer = maxf(player.invuln_timer, 1.0)
	if fx != null:
		fx.spawn_ring(dest, Color("#8C7BFF"), 160.0, 0.55)
		fx.spawn_burst(dest, Color("#B8A6FF"), 22, 270.0)
	if camera != null:
		camera.rotation = 0.0
		camera.zoom = Vector2(user_zoom, user_zoom)
		camera.global_position = dest + CAMERA_OFFSET
		camera.reset_smoothing()
	spawn_boat(island_id, player.active_boat_type, true)
	if hud != null:
		hud.toast("Портальный переход: %s" % String(island.get("name", "")))
	save_game()


# ---------------------------------------------------------------------------
# Прицеливание способностей и авто-цель
# ---------------------------------------------------------------------------

func _auto_aim_enemy(origin: Vector2, max_dist: float) -> Enemy:
	var best: Enemy = null
	var best_d2: float = max_dist * max_dist
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var reach: float = max_dist + e.body_radius
		var d2: float = e.global_position.distance_squared_to(origin)
		if d2 <= reach * reach and d2 < best_d2:
			best_d2 = d2
			best = e
	return best


func get_auto_aim_direction(origin: Vector2, p_range: float) -> Vector2:
	var e: Enemy = _auto_aim_enemy(origin, p_range)
	if e == null:
		return Vector2.ZERO
	var to_e: Vector2 = e.global_position - origin
	if to_e.length() < 0.1:
		return Vector2.ZERO
	return to_e.normalized()


func resolve_aim_point(origin: Vector2, dir: Vector2, p_range: float) -> Vector2:
	var d: Vector2 = dir
	if d.length() < 0.01:
		d = Vector2.RIGHT
	d = d.normalized()
	var best: Enemy = null
	var best_d2: float = INF
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var to_e: Vector2 = e.global_position - origin
		var dist: float = to_e.length()
		if dist > p_range + e.body_radius or dist < 0.1:
			continue
		if dist > 40.0 and d.dot(to_e / dist) < 0.35:
			continue
		var d2: float = dist * dist
		if d2 < best_d2:
			best_d2 = d2
			best = e
	if best != null:
		return best.global_position
	return origin + d * p_range


func _snap_enemy_on_line(origin: Vector2, dir: Vector2, p_range: float, width: float) -> Enemy:
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var best: Enemy = null
	var best_score: float = INF
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var rel: Vector2 = e.global_position - origin
		var along: float = rel.dot(dir)
		if along < -e.body_radius or along > p_range + e.body_radius:
			continue
		var side: float = absf(rel.dot(perp))
		if side > width + e.body_radius:
			continue
		if along > 40.0 and side > (along * 0.42 + e.body_radius):
			continue
		var score: float = side * 4.0 + along * 0.12
		if score < best_score:
			best_score = score
			best = e
	return best


func _snap_enemy_in_cone(origin: Vector2, dir: Vector2, p_range: float, half_angle: float) -> Enemy:
	var best: Enemy = null
	var best_d2: float = INF
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var to_e: Vector2 = e.global_position - origin
		var dist: float = to_e.length()
		if dist > p_range + e.body_radius:
			continue
		if dist > 36.0 and absf(dir.angle_to(to_e)) > half_angle + 0.16:
			continue
		var d2: float = dist * dist
		if d2 < best_d2:
			best_d2 = d2
			best = e
	return best


func _compute_aim(slot: int, anchor_screen: Vector2, pointer_screen: Vector2) -> Dictionary:
	if player == null:
		return {}
	var info: Dictionary = player.get_active_skill_info(slot)
	if info.is_empty():
		return {}
	var kind: String = String(info.get("aim", "aoe"))
	var p_range: float = maxf(40.0, float(info.get("range", 300.0)))
	var p_radius: float = float(info.get("radius", 0.0))
	var half: float = float(info.get("half_angle", 0.6))
	var col: Color = info.get("color", Color("#8CCBFF")) as Color
	var zoom_v: float = camera.zoom.x if camera != null else 1.0
	zoom_v = maxf(zoom_v, 0.1)
	var origin: Vector2 = player.global_position
	var screen_off: Vector2 = pointer_screen - anchor_screen
	var world_off: Vector2 = screen_off / zoom_v
	var dir: Vector2 = world_off
	if dir.length() < 1.0:
		dir = player.facing
	if dir.length() < 0.1:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var snapped: bool = false
	var point: Vector2 = origin
	var self_aoe: bool = false
	if kind == "linear":
		var snap_e: Enemy = _snap_enemy_on_line(origin, dir, p_range, maxf(26.0, p_radius * 0.7))
		if snap_e != null:
			var se: Vector2 = snap_e.global_position - origin
			if se.length() > 0.5:
				dir = se.normalized()
				point = origin + dir * minf(p_range, se.length())
				snapped = true
		if not snapped:
			point = origin + dir * p_range
	elif kind == "cone":
		var cone_e: Enemy = _snap_enemy_in_cone(origin, dir, p_range, half)
		if cone_e != null:
			var ce: Vector2 = cone_e.global_position - origin
			if ce.length() > 0.5:
				dir = ce.normalized()
				snapped = true
		point = origin + dir * p_range
	else:
		self_aoe = p_radius >= p_range * 0.95
		if self_aoe:
			point = origin
		else:
			var want_dist: float = clampf(world_off.length(), 24.0, p_range)
			point = origin + dir * want_dist
	return {
		"type": kind, "dir": dir, "point": point, "range": p_range,
		"radius": p_radius, "half_angle": half, "color": col,
		"snapped": snapped, "self_aoe": self_aoe
	}


func aim_preview_slot(slot: int, anchor_screen: Vector2, pointer_screen: Vector2, canceled: bool) -> void:
	if aim_preview == null or player == null:
		return
	var c: Dictionary = _compute_aim(slot, anchor_screen, pointer_screen)
	if c.is_empty():
		aim_preview.clear_aim()
		return
	var origin: Vector2 = player.global_position
	var kind: String = String(c["type"])
	var point: Vector2 = c["point"] as Vector2
	var dir: Vector2 = c["dir"] as Vector2
	var p_range: float = float(c["range"])
	var end_pos: Vector2 = point
	if kind != "aoe":
		end_pos = origin + dir * p_range
	elif bool(c["self_aoe"]):
		end_pos = origin
	aim_preview.set_aim(kind, origin, end_pos, dir, p_range, float(c["radius"]), float(c["half_angle"]), c["color"] as Color, bool(c["snapped"]), canceled)


func set_aim_preview(kind: String, origin: Vector2, end_pos: Vector2, dir: Vector2, p_range: float, radius: float, half_angle: float, color: Color, snapped: bool, canceled: bool = false) -> void:
	if aim_preview != null:
		aim_preview.set_aim(kind, origin, end_pos, dir, p_range, radius, half_angle, color, snapped, canceled)


func clear_aim_preview() -> void:
	if aim_preview != null:
		aim_preview.clear_aim()


func cast_slot_aimed(slot: int, anchor_screen: Vector2, pointer_screen: Vector2, canceled: bool, hold: bool = false) -> void:
	if player == null:
		return
	if canceled:
		clear_aim_preview()
		return
	if not game_started or player.dead or player.in_boat or dialogue_open or is_modal_open():
		clear_aim_preview()
		return
	var c: Dictionary = _compute_aim(slot, anchor_screen, pointer_screen)
	clear_aim_preview()
	if c.is_empty():
		return
	var kind: String = String(c["type"])
	var aim_point: Vector2 = Vector2.INF
	if kind == "aoe":
		aim_point = c["point"] as Vector2
	player.use_skill(slot, c["dir"] as Vector2, aim_point, hold)


func tap_cast_slot(slot: int, hold: bool = false) -> void:
	if player == null:
		return
	clear_aim_preview()
	if not game_started or player.dead or player.in_boat or dialogue_open or is_modal_open():
		return
	var info: Dictionary = player.get_active_skill_info(slot)
	if info.is_empty():
		player.use_skill(slot, Vector2.ZERO, Vector2.INF, hold)
		return
	var origin: Vector2 = player.global_position
	var p_range: float = maxf(40.0, float(info.get("range", 300.0)))
	var kind: String = String(info.get("aim", "aoe"))
	var target_e: Enemy = _auto_aim_enemy(origin, p_range)
	var dir: Vector2 = player.facing
	if target_e != null:
		var to_e: Vector2 = target_e.global_position - origin
		if to_e.length() > 0.1:
			dir = to_e.normalized()
	if dir.length() < 0.1:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var aim_point: Vector2 = Vector2.INF
	if kind == "aoe":
		var p_radius: float = float(info.get("radius", 0.0))
		if p_radius >= p_range * 0.95:
			aim_point = origin
		elif target_e != null:
			aim_point = target_e.global_position
		else:
			aim_point = origin + dir * p_range
	player.use_skill(slot, dir, aim_point, hold)


func _clamp_aim_point(origin: Vector2, dir: Vector2, aim_point: Vector2, p_range: float, fallback_frac: float = 1.0) -> Vector2:
	if aim_point != Vector2.INF and is_finite(aim_point.x) and is_finite(aim_point.y):
		var rel: Vector2 = aim_point - origin
		if rel.length() > p_range:
			return origin + rel.normalized() * p_range
		return aim_point
	return origin + dir * p_range * fallback_frac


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


## Короткий хитстоп: мир на мгновение почти замирает, затем плавно возвращается.
func hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	var now_ms: int = Time.get_ticks_msec()
	var until: int = now_ms + int(duration * 1000.0)
	if until > _hitstop_until_ms:
		_hitstop_until_ms = until
	if Engine.time_scale > 0.05:
		Engine.time_scale = 0.05


func _exit_tree() -> void:
	_hitstop_until_ms = 0
	if Engine.time_scale < 1.0:
		Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if _hitstop_until_ms > 0 and Time.get_ticks_msec() >= _hitstop_until_ms:
		_hitstop_until_ms = 0
		if Engine.time_scale < 1.0:
			Engine.time_scale = 1.0
	world_time += delta
	if _save_pending:
		_save_wait += delta
		if _save_wait >= 1.6:
			save_game()
	_update_camera(delta)
	# Предпрогрев островов: ровно один остров за кадр на старте (пока идёт выбор героини).
	if _prewarm_index < _prewarm_queue.size():
		var piv: IslandView = _prewarm_queue[_prewarm_index]
		_prewarm_index += 1
		if is_instance_valid(piv) and not piv.pending_island.is_empty():
			piv.setup(piv.pending_island)
			piv.pending_island = {}
			piv.visible = true
			piv.modulate.a = 0.0
			piv.set_near_active(false)
			piv.queue_redraw()
		if _prewarm_index >= _prewarm_queue.size():
			_prewarm_queue.clear()
			_prewarm_index = 0
			_update_enemy_activation()
	if dialogue_open:
		if dialogue_npc == null or not is_instance_valid(dialogue_npc) or player == null:
			end_dialogue()
		else:
			var ld2: float = dialogue_npc.global_position.distance_squared_to(player.global_position)
			if ld2 > DIALOGUE_LEAVE_DIST * DIALOGUE_LEAVE_DIST:
				end_dialogue()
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
		activation_timer = ENEMY_LOD_INTERVAL
		_update_enemy_activation()
	hint_timer -= delta
	if hint_timer <= 0.0:
		hint_timer = HINT_UPDATE_INTERVAL
		if game_started and not is_modal_open() and not dialogue_open and player != null:
			interaction_hint = String(_find_interaction().get("hint", ""))
		else:
			interaction_hint = ""


## Камера ведётся каждый кадр отрисовки по интерполированной позиции игрока:
## позиция не квантуется 60 Гц-тиками, поэтому движение плавное на 90/120 Гц экранах.
func _update_camera(delta: float) -> void:
	if _cam_blend != _cam_blend_target:
		var step: float = delta / DIALOGUE_BLEND_TIME
		if _cam_blend < _cam_blend_target:
			_cam_blend = minf(_cam_blend_target, _cam_blend + step)
		else:
			_cam_blend = maxf(_cam_blend_target, _cam_blend - step)
	if player == null or camera == null:
		return
	target_zoom = clampf(target_zoom, ZOOM_MIN, ZOOM_MAX)
	if not dialogue_open:
		user_zoom = target_zoom
	var eased: float = _cam_blend * _cam_blend * (3.0 - 2.0 * _cam_blend)
	# Камера строго от NPC: фокус между NPC и игроком, zoom 1.65, наклон до 0.035 рад.
	var dzoom: float = 1.65
	# Ручная интерполяция между прошлым и текущим физическим тактом игрока:
	# камера движется в темпе отрисовки (90/120 Гц), без 60 Гц ступенек.
	var pf: float = Engine.get_physics_interpolation_fraction()
	var ppos: Vector2 = _prev_player_pos.lerp(player.global_position, pf)
	if _prev_player_pos.distance_squared_to(player.global_position) > 360000.0:
		ppos = player.global_position
	var cam_target_pos: Vector2 = ppos + CAMERA_OFFSET
	var want_rot: float = 0.0
	if eased > 0.001 and dialogue_npc != null and is_instance_valid(dialogue_npc):
		var npos: Vector2 = dialogue_npc.global_position
		var focus_pos: Vector2 = npos.lerp(ppos, 0.24) + Vector2(0.0, 38.0)
		cam_target_pos = cam_target_pos.lerp(focus_pos, eased)
		var to_npc: Vector2 = npos - ppos
		want_rot = clampf(to_npc.x * 0.00035, -0.035, 0.035)
	camera.global_position = cam_target_pos
	var eff_zoom: float = lerpf(user_zoom, dzoom, eased)
	var cur_z: float = camera.zoom.x
	var new_z: float = lerpf(cur_z, eff_zoom, 1.0 - exp(-10.0 * delta))
	if absf(new_z - eff_zoom) < 0.0005:
		new_z = eff_zoom
	camera.zoom = Vector2(new_z, new_z)
	var new_rot: float = lerp_angle(camera.rotation, want_rot * eased, 1.0 - exp(-8.0 * delta))
	if absf(new_rot) < 0.0003:
		new_rot = 0.0
	camera.rotation = new_rot
	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		var sk: float = clampf(shake_timer / maxf(shake_duration, 0.01), 0.0, 1.0)
		camera.offset = Vector2(sin(world_time * 147.0), cos(world_time * 131.0)) * shake_strength * sk
		if shake_timer <= 0.0:
			shake_strength = 0.0
			camera.offset = Vector2.ZERO
	elif camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO


func _update_enemy_activation() -> void:
	if player == null:
		return
	var cam_pos: Vector2 = camera.global_position if camera != null else player.global_position
	var near_d2: float = ENEMY_NEAR_DIST * ENEMY_NEAR_DIST
	var decor_on_d2: float = DECOR_ON_DIST * DECOR_ON_DIST
	var decor_off_d2: float = DECOR_OFF_DIST * DECOR_OFF_DIST
	var isl_vis_d2: float = ISLAND_VISIBLE_DIST * ISLAND_VISIBLE_DIST
	var isl_hide_d2: float = ISLAND_HIDE_DIST * ISLAND_HIDE_DIST
	# Враги: гистерезис включения 1600 / выключения 1800 px, упрощённый тик дальше 1100 px.
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var d2: float = e.global_position.distance_squared_to(cam_pos)
		if e.lod_tier >= 2:
			if d2 <= decor_on_d2:
				e.apply_lod(1 if d2 > near_d2 else 0)
		else:
			if d2 >= decor_off_d2:
				e.apply_lod(2)
			elif d2 > near_d2:
				e.apply_lod(1)
			else:
				e.apply_lod(0)
	# NPC и лодки: те же пороги с гистерезисом, без мигания на границе.
	for npc in npcs:
		if not is_instance_valid(npc):
			continue
		var nd2: float = npc.global_position.distance_squared_to(cam_pos)
		var npc_near: bool = npc.visible
		if npc.visible:
			if nd2 >= decor_off_d2:
				npc_near = false
		elif nd2 <= decor_on_d2:
			npc_near = true
		npc.set_sleeping(not npc_near)
	for boat in boats:
		if not is_instance_valid(boat):
			continue
		var bd2: float = boat.global_position.distance_squared_to(cam_pos)
		var boat_near: bool = boat.visible
		if boat.boarded:
			boat_near = true
		elif boat.visible:
			if bd2 >= decor_off_d2:
				boat_near = false
		elif bd2 <= decor_on_d2:
			boat_near = true
		boat.set_sleeping(not boat_near)
	# Острова и берег/причал: видимость до 4600 px, fade 4600 -> 3600,
	# мелкий декор/анимация прибоя — гистерезис 1600 / 1800 px.
	_vis_islands.clear()
	for iv in island_views:
		if not is_instance_valid(iv) or not iv.prewarmed:
			continue
		var d2i: float = iv.global_position.distance_squared_to(cam_pos)
		var show_isl: bool = iv.visible
		if iv.visible:
			if d2i > isl_hide_d2:
				show_isl = false
		elif d2i <= isl_vis_d2:
			show_isl = true
		if iv.visible != show_isl:
			iv.visible = show_isl
		if show_isl and d2i <= isl_vis_d2:
			iv.modulate.a = clampf(inverse_lerp(ISLAND_VISIBLE_DIST, ISLAND_FADE_FULL_DIST, sqrt(d2i)), 0.0, 1.0)
			_vis_islands.append(iv)
			var near_now: bool = iv.near_active
			if near_now:
				if d2i >= decor_off_d2:
					near_now = false
			elif d2i <= decor_on_d2:
				near_now = true
			iv.set_near_active(near_now)
		elif not show_isl:
			iv.modulate.a = 0.0
			iv.set_near_active(false)
	# Плавный fade видимых островов по расстоянию (пересчёт 4 раза/с вместо каждого кадра).
	for iv in _vis_islands:
		if not is_instance_valid(iv) or not iv.visible:
			continue
		var idist: float = sqrt(iv.global_position.distance_squared_to(cam_pos))
		iv.modulate.a = clampf(inverse_lerp(ISLAND_VISIBLE_DIST, ISLAND_FADE_FULL_DIST, idist), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	# Родитель обрабатывается раньше Player: здесь ещё позиция прошлого такта.
	if player != null:
		_prev_player_pos = player.global_position
	if not game_started or is_modal_open() or player == null:
		return
	_update_projectiles(delta)
	_update_dragon_fx(delta)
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
	for boat in boats:
		if not is_instance_valid(boat) or boat.boarded:
			continue
		if boat.global_position.distance_squared_to(player.global_position) < 46.0 * 46.0:
			# Посадка срабатывает только на воде: проверку суши делаем лишь рядом с лодкой.
			if is_on_land(player.global_position):
				return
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

func _launch_projectile(origin: Vector2, dir: Vector2, speed: float, color: Color, radius: float, damage: float, life: float, element: String, aoe: float = 0.0, pierce: bool = false, knockback: float = 120.0, slow: float = 0.0, stun: float = 0.0, source_slot: String = "fruit", is_skill: bool = true, opens_combo: bool = true) -> void:
	if fx != null:
		fx.wake()
	projectiles.append({
		"pos": origin, "vel": dir.normalized() * speed, "color": color, "radius": radius,
		"damage": damage, "life": life, "element": element, "aoe": aoe, "pierce": pierce,
		"knockback": knockback, "slow": slow, "stun": stun, "hit": {}, "exploded": false,
		"source_slot": source_slot, "is_skill": is_skill, "opens_combo": opens_combo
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
			var reach: float = prad + enemy.body_radius
			if enemy.global_position.distance_squared_to(pos) > reach * reach:
				continue
			hit_map[eid] = true
			var kb: Vector2 = vel.normalized() * float(p["knockback"])
			var pslot: String = String(p.get("source_slot", "fruit"))
			var pskill: bool = bool(p.get("is_skill", true))
			var popen: bool = bool(p.get("opens_combo", true))
			enemy.take_damage(float(p["damage"]), String(p["element"]), kb, float(p["slow"]), float(p["stun"]), pslot, popen, pskill)
			var aoe: float = float(p["aoe"])
			if aoe > 0.0 and not bool(p.get("exploded", false)):
				p["exploded"] = true
				_explode_at(pos, aoe, float(p["damage"]) * 0.65, String(p["element"]), float(p["knockback"]) * 0.8, p["color"] as Color, 0.0, 0.0, pslot, pskill, false)
			if not bool(p["pierce"]):
				removed = true
				break
		if not removed and float(p["life"]) <= 0.0:
			var aoe2: float = float(p["aoe"])
			if aoe2 > 0.0 and not bool(p.get("exploded", false)):
				p["exploded"] = true
				_explode_at(pos, aoe2, float(p["damage"]) * 0.65, String(p["element"]), float(p["knockback"]) * 0.8, p["color"] as Color, 0.0, 0.0, String(p.get("source_slot", "fruit")), bool(p.get("is_skill", true)), false)
			removed = true
		if removed:
			projectiles.remove_at(i)
			if fx != null:
				fx.spawn_burst(pos, p["color"] as Color, 5, 130.0)
		else:
			projectiles[i] = p
		i -= 1


func _explode_at(pos: Vector2, radius: float, damage: float, element: String, knockback: float, color: Color, slow: float = 0.0, stun: float = 0.0, source_slot: String = "", is_skill: bool = false, opens_combo: bool = false) -> void:
	if fx != null:
		fx.spawn_ring(pos, color, radius, 0.36)
		fx.spawn_burst(pos, color, 12, 240.0)
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		var rr: float = radius + e.body_radius
		if e.global_position.distance_squared_to(pos) <= rr * rr:
			var d: Vector2 = e.global_position - pos
			if d.length_squared() < 1.0:
				d = Vector2.RIGHT
			e.take_damage(damage, element, d.normalized() * knockback, slow, stun, source_slot, opens_combo, is_skill)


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
	var best_d2: float = max_dist * max_dist
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var reach: float = max_dist + e.body_radius
		var d2: float = e.global_position.distance_squared_to(origin)
		if d2 <= reach * reach and d2 < best_d2:
			best_d2 = d2
			best = e
	return best


func _hit_circle(center: Vector2, radius: float, damage: float, element: String, knockback: float, slow: float = 0.0, stun: float = 0.0, source_slot: String = "", is_skill: bool = false, opens_combo: bool = false) -> void:
	if net != null:
		net.hit_rivals_circle(center, radius, damage, source_slot if source_slot != "" else "fruit")
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		var rr: float = radius + e.body_radius
		if e.global_position.distance_squared_to(center) <= rr * rr:
			var d: Vector2 = e.global_position - center
			if d.length_squared() < 1.0:
				d = Vector2.RIGHT
			e.take_damage(damage, element, d.normalized() * knockback, slow, stun, source_slot, opens_combo, is_skill)


func _hit_cone(origin: Vector2, dir: Vector2, radius: float, half_angle: float, damage: float, element: String, knockback: float, slow: float = 0.0, stun: float = 0.0, source_slot: String = "", is_skill: bool = false, opens_combo: bool = false) -> void:
	if net != null:
		net.hit_rivals_cone(origin, dir, radius, half_angle, damage, source_slot if source_slot != "" else "fruit")
		net.hit_remote_players_cone(origin, dir, radius, half_angle, damage)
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
		e.take_damage(damage, element, dir * knockback, slow, stun, source_slot, opens_combo, is_skill)


func _hit_segment(a: Vector2, b: Vector2, width: float, damage: float, element: String, knockback: float, slow: float = 0.0, stun: float = 0.0, source_slot: String = "", is_skill: bool = false, opens_combo: bool = false) -> void:
	if net != null:
		net.hit_rivals_segment(a, b, width, damage, source_slot if source_slot != "" else "fruit")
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
		var ww: float = width + e.body_radius
		if e.global_position.distance_squared_to(closest) <= ww * ww:
			e.take_damage(damage, element, ndir * knockback, slow, stun, source_slot, opens_combo, is_skill)


# ---------------------------------------------------------------------------
# Навыки мечей (Z / X у каждого из 9 мечей)
# ---------------------------------------------------------------------------

func cast_sword_skill(sword_id: String, slot: int, origin: Vector2, dir: Vector2, caster: Player, aim_point: Vector2 = Vector2.INF) -> void:
	if caster == null:
		return
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var sdata: Dictionary = SwordData.sword(sword_id)
	if sdata.is_empty():
		return
	var sskills: Array = sdata.get("skills", []) as Array
	if slot < 0 or slot >= sskills.size():
		return
	var sk: Dictionary = sskills[slot] as Dictionary
	var kind: String = String(sk.get("kind", ""))
	var p_range: float = maxf(40.0, float(sk.get("range", 300.0)))
	var radius: float = float(sk.get("radius", 0.0))
	var half_angle: float = float(sk.get("half_angle", 0.6))
	var mult: float = float(sk.get("dmg_mult", 1.0))
	var scol: Color = sk.get("color", sdata.get("color", Color("#E8F4FF"))) as Color
	var base_dmg: float = float(sdata.get("damage", 24.0)) + float(caster.level) * 1.2 + float(int(caster.stats.get("sword", 1))) * 4.2 + caster.sword_mastery * 0.16 + float(caster.weapon_level) * 4.0
	if caster.aura_active:
		base_dmg *= 1.3
	var dmg: float = base_dmg * mult
	match kind:
		"slash_wave":
			var speed: float = 640.0
			var life: float = clampf(p_range / speed, 0.35, 1.1)
			_launch_projectile(origin + dir * 34.0, dir, speed, scol, maxf(20.0, radius), dmg, life, "physical", 0.0, true, 150.0, 0.0, 0.0, "sword", true, false)
			if fx != null:
				fx.spawn_slash(origin + dir * 26.0, dir.angle(), scol, 150.0, 1.3, 0.26)
				fx.spawn_ring(origin + dir * 30.0, scol, 90.0, 0.26)
		"spin_slash":
			var sc: Vector2 = origin
			if aim_point != Vector2.INF and is_finite(aim_point.x) and is_finite(aim_point.y):
				if aim_point.distance_squared_to(origin) < (p_range + radius) * (p_range + radius):
					sc = origin
			_hit_circle(sc, radius, dmg, "physical", 170.0, 0.0, 0.18, "sword", true, false)
			if fx != null:
				fx.spawn_slash(origin, dir.angle(), scol, radius * 1.15, 2.6, 0.32)
				fx.spawn_slash(origin, dir.angle() + PI, scol.lightened(0.2), radius * 1.05, 2.2, 0.3)
				fx.spawn_ring(origin, scol, radius * 1.05, 0.34)
				fx.spawn_burst(origin, scol, 12, 240.0)
		"cleave":
			_hit_cone(origin, dir, p_range, half_angle, dmg, "physical", 240.0, 0.0, 0.2, "sword", true, false)
			if fx != null:
				fx.spawn_slash(origin + dir * 24.0, dir.angle(), scol, p_range, 2.3, 0.3)
				fx.spawn_shockwave(origin + dir * 20.0, scol, p_range * 0.9, 0.34)
				fx.spawn_burst(origin + dir * 60.0, scol, 10, 210.0)
		"dash_strike":
			var dtarget: Vector2 = _travel_point(origin, dir, p_range)
			_hit_segment(origin, dtarget, maxf(radius, 52.0), dmg, "physical", 220.0, 0.0, 0.22, "sword", true, false)
			caster.global_position = dtarget
			caster.invuln_timer = maxf(caster.invuln_timer, 0.36)
			if fx != null:
				for k in range(1, 5):
					fx.spawn_afterimage(origin.lerp(dtarget, float(k) / 4.0), dir, scol, 0.26)
				fx.spawn_slash(dtarget, dir.angle(), scol, maxf(radius, 60.0) * 1.8, 1.0, 0.28)
				fx.spawn_ring(dtarget, scol, maxf(radius, 60.0) * 1.4, 0.34)
				fx.spawn_burst(dtarget, scol, 12, 230.0)
		"ground_breaker":
			var gpoint: Vector2 = _clamp_aim_point(origin, dir, aim_point, p_range, 0.62)
			_hit_circle(gpoint, radius, dmg, "physical", 300.0, 0.0, 0.45, "sword", true, false)
			if fx != null:
				fx.spawn_ring(gpoint, scol, radius, 0.42)
				fx.spawn_shockwave(gpoint, scol, radius * 1.25, 0.48)
				fx.spawn_burst(gpoint, scol, 18, 290.0)
				fx.spawn_burst(origin.lerp(gpoint, 0.4), scol.darkened(0.15), 8, 180.0)
		"cross_cut":
			_hit_cone(origin, dir, p_range, half_angle, dmg, "physical", 180.0, 0.0, 0.12, "sword", true, false)
			if fx != null:
				var perp_c: Vector2 = dir.orthogonal()
				fx.spawn_slash(origin + dir * 20.0, dir.angle(), scol, p_range, 1.5, 0.28)
				fx.spawn_slash(origin + dir * 20.0, dir.angle() + 0.55, scol.lightened(0.22), p_range * 0.92, 1.3, 0.3)
				fx.spawn_slash(origin + dir * 20.0, dir.angle() - 0.55, scol.lightened(0.32), p_range * 0.88, 1.2, 0.32)
				fx.spawn_burst(origin + dir * 70.0 + perp_c * 6.0, scol, 12, 230.0)
		"tempest":
			var tpoint: Vector2 = _clamp_aim_point(origin, dir, aim_point, p_range, 0.58)
			_hit_circle(tpoint, radius, dmg, "physical", 230.0, 0.0, 0.35, "sword", true, false)
			if fx != null:
				fx.spawn_ring(tpoint, scol, radius, 0.45)
				fx.spawn_ring(tpoint, scol.lightened(0.25), radius * 0.72, 0.38)
				fx.spawn_slash(tpoint, dir.angle(), scol, radius * 0.95, 2.8, 0.36)
				fx.spawn_slash(tpoint, dir.angle() + PI * 0.5, scol.lightened(0.18), radius * 0.82, 2.4, 0.34)
				fx.spawn_burst(tpoint, scol, 20, 280.0)
		"piercing_thrust":
			var end_pos: Vector2 = origin + dir * p_range
			var narrow: float = maxf(24.0, radius)
			_hit_segment(origin, end_pos, narrow, dmg, "physical", 190.0, 0.0, 0.2, "sword", true, false)
			if fx != null:
				fx.spawn_bolt(origin + dir * 12.0, end_pos, scol, 0.28)
				fx.spawn_slash(origin + dir * 28.0, dir.angle(), scol, 170.0, 0.6, 0.28)
				for k in range(1, 4):
					fx.spawn_ring(origin.lerp(end_pos, float(k) / 3.0), scol, narrow * 1.8, 0.26)
		_:
			_hit_circle(origin, maxf(radius, 90.0), dmg, "physical", 160.0, 0.0, 0.0, "sword", true, false)
	if fx != null:
		fx.spawn_sword_skill_vfx(sword_id, slot, origin, dir, 130.0 + float(slot) * 18.0, scol)


func cast_fruit_skill(fruit_id: String, slot: int, origin: Vector2, dir: Vector2, caster: Player, aim_point: Vector2 = Vector2.INF, hold: bool = false) -> void:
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
	if fruit_id == Player.DRAGON_ID:
		_cast_dragon_skill(kind, origin, dir, caster, aim_point, hold, base_dmg, fcol)
		return
	match kind:
		"whirlwind":
			_hit_circle(origin, 138.0, base_dmg, "wind", 190.0, 0.0, 0.0, "fruit", true, true)
			if fx != null:
				fx.spawn_ring(origin, fcol, 140.0, 0.36)
				fx.spawn_burst(origin, fcol, 16, 260.0)
				fx.spawn_slash(origin, dir.angle(), fcol, 132.0, 6.0, 0.3)
		"burst":
			_hit_cone(origin, dir, 200.0, 0.75, base_dmg * 1.15, "wind", 440.0, 0.0, 0.15, "fruit", true, true)
			if fx != null:
				fx.spawn_ring(origin + dir * 70.0, fcol, 150.0, 0.32)
				fx.spawn_burst(origin + dir * 80.0, fcol, 14, 300.0)
		"tornado":
			_launch_projectile(origin + dir * 44.0, dir, 150.0, fcol, 52.0, base_dmg * 1.3, 1.25, "wind", 0.0, true, 120.0, 0.8, 0.0, "fruit", true, true)
			if fx != null:
				fx.spawn_ring(origin, fcol, 170.0, 0.4)
		"slash":
			_hit_cone(origin, dir, 162.0, 0.72, base_dmg * 1.05, "physical", 120.0, 0.0, 0.0, "fruit", true, true)
			if fx != null:
				fx.spawn_slash(origin, dir.angle(), fcol, 150.0, 1.6, 0.26)
		"cross":
			var perp: Vector2 = dir.rotated(PI * 0.5)
			_hit_cone(origin, dir, 185.0, 0.42, base_dmg * 1.15, "physical", 160.0, 0.0, 0.0, "fruit", true, true)
			_hit_cone(origin, perp, 185.0, 0.42, base_dmg * 1.15, "physical", 160.0, 0.0, 0.0, "fruit", true, true)
			_hit_cone(origin, -perp, 185.0, 0.42, base_dmg * 1.15, "physical", 160.0, 0.0, 0.0, "fruit", true, true)
			if fx != null:
				fx.spawn_slash(origin, dir.angle(), fcol, 170.0, 1.0, 0.28)
				fx.spawn_slash(origin, perp.angle(), fcol, 170.0, 1.0, 0.28)
		"flurry":
			for k in range(3):
				var fk: float = float(k)
				_hit_cone(origin, dir, 205.0, 1.0, base_dmg * 0.62, "physical", 110.0 + fk * 20.0, 0.0, 0.0, "fruit", true, true)
				if fx != null:
					fx.spawn_slash(origin + dir * 10.0, dir.angle() + (fk - 1.0) * 0.35, fcol, 190.0 - fk * 14.0, 1.5, 0.3 + fk * 0.08)
			if fx != null:
				fx.spawn_ring(origin, fcol, 150.0, 0.35)
		"fireball":
			_launch_projectile(origin + dir * 34.0, dir, 560.0, fcol, 16.0, base_dmg * 1.15, 1.5, "fire", 88.0, false, 150.0, 0.0, 0.0, "fruit", true, true)
		"fire_dash":
			var target: Vector2 = _travel_point(origin, dir, 190.0)
			caster.global_position = target
			caster.invuln_timer = maxf(caster.invuln_timer, 0.35)
			if fx != null:
				for k in range(1, 5):
					fx.spawn_burst(origin.lerp(target, float(k) / 4.0), fcol, 6, 130.0)
				fx.spawn_ring(target, fcol, 120.0, 0.34)
			_hit_circle(origin.lerp(target, 0.5), 122.0, base_dmg * 1.1, "fire", 180.0, 0.0, 0.0, "fruit", true, true)
		"inferno":
			var center: Vector2 = _clamp_aim_point(origin, dir, aim_point, 300.0, 80.0 / 300.0)
			_hit_circle(center, 255.0, base_dmg * 1.4, "fire", 260.0, 2.0, 0.0, "fruit", true, true)
			if fx != null:
				fx.spawn_ring(center, fcol, 250.0, 0.5)
				var perp2: Vector2 = dir.orthogonal()
				for k in range(3):
					var off: Vector2 = dir * (float(k - 1) * 80.0) + perp2 * (float((k + 1) % 3 - 1) * 70.0)
					fx.spawn_ring(center + off, Color("#FFB35C"), 120.0, 0.42)
					fx.spawn_burst(center + off, fcol, 10, 230.0)
		"ice_shard":
			_launch_projectile(origin + dir * 30.0, dir, 640.0, fcol, 12.0, base_dmg * 1.05, 1.15, "ice", 0.0, false, 120.0, 2.6, 0.25, "fruit", true, true)
		"frost_nova":
			_hit_circle(origin, 195.0, base_dmg * 0.9, "ice", 80.0, 3.0, 0.9, "fruit", true, true)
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
			_hit_segment(origin, end, 44.0, base_dmg * 1.1, "light", 140.0, 0.0, 0.0, "fruit", true, true)
		"flash":
			_hit_circle(origin, 225.0, base_dmg * 0.8, "light", 280.0, 0.0, 1.3, "fruit", true, true)
			if fx != null:
				fx.spawn_ring(origin, Color("#FFE680"), 225.0, 0.45)
				fx.spawn_burst(origin, Color("#FFF2B8"), 24, 320.0)
		"flight":
			caster.start_flight(6.5)
		"magma_ball":
			_launch_projectile(origin + dir * 34.0, dir, 430.0, fcol, 24.0, base_dmg * 1.2, 1.5, "magma", 125.0, false, 220.0, 1.0, 0.0, "fruit", true, true)
		"lava_wave":
			_hit_cone(origin, dir, 285.0, 0.55, base_dmg * 1.2, "magma", 230.0, 1.5, 0.0, "fruit", true, true)
			if fx != null:
				var wc: Vector2 = origin + dir * 120.0
				fx.spawn_slash(wc, dir.angle(), fcol, 150.0, 1.5, 0.35)
				fx.spawn_burst(wc, fcol, 18, 280.0)
		"eruption":
			var ec: Vector2 = _clamp_aim_point(origin, dir, aim_point, 360.0, 0.45)
			var pdir: Vector2 = dir.orthogonal()
			for k in range(3):
				var ep: Vector2 = ec + dir * (float(k - 1) * 88.0) + pdir * (float(k - 1) * 46.0)
				_hit_circle(ep, 108.0, base_dmg * 0.85, "magma", 200.0, 0.0, 0.0, "fruit", true, true)
				if fx != null:
					fx.spawn_ring(ep, fcol, 108.0, 0.38)
					fx.spawn_burst(ep, Color("#FFB35C"), 12, 230.0)
		"bolt":
			var has_aim_b: bool = aim_point != Vector2.INF and is_finite(aim_point.x) and is_finite(aim_point.y)
			var target_e: Enemy = null
			if not has_aim_b:
				target_e = _nearest_enemy(origin, 560.0)
			var bp: Vector2
			if has_aim_b:
				bp = _clamp_aim_point(origin, dir, aim_point, 560.0)
			elif target_e != null:
				bp = target_e.global_position
			else:
				bp = origin + dir * 280.0
			if fx != null:
				fx.spawn_bolt(bp + Vector2(0.0, -320.0), bp, fcol, 0.28)
				fx.spawn_ring(bp, fcol, 80.0, 0.3)
			if target_e != null:
				target_e.take_damage(base_dmg * 1.2, "thunder", Vector2.ZERO, 0.0, 0.65, "fruit", true, true)
			else:
				_hit_circle(bp, 80.0, base_dmg * 1.2, "thunder", 0.0, 0.0, 0.65, "fruit", true, true)
		"shock":
			_hit_circle(origin, 235.0, base_dmg * 0.95, "thunder", 210.0, 0.0, 0.85, "fruit", true, true)
			if fx != null:
				fx.spawn_ring(origin, fcol, 235.0, 0.4)
				fx.spawn_burst(origin, fcol, 18, 300.0)
		"storm":
			var scenter: Vector2 = _clamp_aim_point(origin, dir, aim_point, 600.0, 260.0 / 600.0)
			var storm_r2: float = 600.0 * 600.0
			for pick in range(6):
				var best: Enemy = null
				var best_d2: float = storm_r2
				for e in enemies:
					if not is_instance_valid(e) or e.dead:
						continue
					var d2: float = e.global_position.distance_squared_to(scenter)
					if d2 <= best_d2 and float(e.get_meta("storm_pick", 0.0)) < world_time:
						best_d2 = d2
						best = e
				if best == null:
					break
				best.set_meta("storm_pick", world_time + 1.0)
				var tp2: Vector2 = best.global_position
				if fx != null:
					fx.spawn_bolt(tp2 + Vector2(float(pick % 3 - 1) * 46.0, -330.0), tp2, fcol, 0.3 + float(pick) * 0.05)
					fx.spawn_ring(tp2, fcol, 76.0, 0.3)
				best.take_damage(base_dmg, "thunder", Vector2.ZERO, 0.0, 0.55, "fruit", true, true)
			var any_storm: bool = false
			for e in enemies:
				if is_instance_valid(e) and not e.dead and e.global_position.distance_squared_to(scenter) <= storm_r2:
					any_storm = true
					break
			if not any_storm:
				if fx != null:
					fx.spawn_bolt(scenter + Vector2(0.0, -320.0), scenter, fcol, 0.28)
					fx.spawn_ring(scenter, fcol, 76.0, 0.3)
		"portal_strike":
			var pdest: Vector2 = _travel_point(origin, dir, 180.0)
			caster.global_position = pdest
			caster.invuln_timer = maxf(caster.invuln_timer, 0.3)
			_hit_segment(origin, pdest, 70.0, base_dmg * 1.25, "portal", 180.0, 0.0, 0.1, "fruit", true, true)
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
	if fx != null and fruit_id != Player.DRAGON_ID:
		fx.spawn_fruit_vfx(fruit_id, slot, origin, dir, 140.0 + float(slot) * 22.0, fcol)


# ---------------------------------------------------------------------------
# Дракон (Восток): навыки, канал Z, отложенные события и огненная струя M1
# ---------------------------------------------------------------------------

func _dragon_mouth(caster: Player) -> Vector2:
	if caster.is_dragon_east_form():
		return caster.dragon_mouth_world()
	var f: Vector2 = caster.facing
	if f.length() < 0.1:
		f = Vector2.RIGHT
	f = f.normalized()
	return caster.global_position + f * 26.0 + Vector2(0.0, -18.0)


func _dragon_m1_dmg(caster: Player) -> float:
	var dmg: float = 13.0 + float(caster.level) * 1.25 + float(int(caster.stats.get("fruit", 1))) * 3.2 + caster.get_fruit_mastery(Player.DRAGON_ID) * 0.11
	if caster.aura_active:
		dmg *= 1.3
	return dmg


func _ignite_circle(center: Vector2, radius: float, duration: float, dps: float) -> void:
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		var rr: float = radius + e.body_radius
		if e.global_position.distance_squared_to(center) <= rr * rr:
			e.apply_burn(duration, dps)


func _ignite_cone(origin: Vector2, dir: Vector2, radius: float, half_angle: float, duration: float, dps: float) -> void:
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
		e.apply_burn(duration, dps)


func _ignite_segment(a: Vector2, b: Vector2, width: float, duration: float, dps: float) -> void:
	var ab: Vector2 = b - a
	var len_sq: float = maxf(ab.length_squared(), 0.001)
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Enemy = enemies[i]
		i -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		var t: float = clampf((e.global_position - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		var ww: float = width + e.body_radius
		if e.global_position.distance_squared_to(closest) <= ww * ww:
			e.apply_burn(duration, dps)


## Непрерывная струя пламени из пасти (East M1 при удержании атаки).
func dragon_jet_tick(caster: Player, delta: float) -> void:
	if caster == null or not is_instance_valid(caster) or caster.dead:
		return
	if not caster.is_dragon_east_form():
		return
	caster.drain_fury(3.2 * delta)
	if not caster.is_dragon_east_form():
		return
	_dragon_jet_accum += delta
	_dragon_jet_fx_accum += delta
	var dir: Vector2 = caster.facing
	if dir.length() < 0.1:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var mouth: Vector2 = _dragon_mouth(caster)
	var end: Vector2 = mouth + dir * 360.0
	if _dragon_jet_fx_accum >= 0.065 and fx != null:
		_dragon_jet_fx_accum = 0.0
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var wob: float = sin(world_time * 18.0) * 12.0
		fx.spawn_dragon_jet(mouth, end + perp * wob, 20.0, 0.18)
		if rng.randf() < 0.35:
			fx.spawn_spark(end + perp * wob, DRAGON_COL_CORE, 3.4, 0.22)
	if _dragon_jet_accum >= 0.12:
		_dragon_jet_accum = 0.0
		var tick_dmg: float = _dragon_m1_dmg(caster) * 0.40
		_hit_segment(mouth, end, 28.0, tick_dmg, "fire", 60.0, 0.0, 0.0, "fruit", false, false)
		_ignite_segment(mouth, end, 36.0, 2.2, tick_dmg * 0.30)


func _cast_dragon_skill(kind: String, origin: Vector2, dir: Vector2, caster: Player, aim_point: Vector2, hold: bool, base_dmg: float, fcol: Color) -> void:
	match kind:
		"dragon_heatwave":
			var mouth_z: Vector2 = _dragon_mouth(caster)
			if hold:
				# Удержание: три спирали стягивают врагов к фокусу, затем добивающий луч с кольцом у пасти.
				var focus: Vector2 = _clamp_aim_point(origin, dir, aim_point, 520.0, 0.72)
				dragon_channel = {
					"caster": caster,
					"origin": origin,
					"focus": focus,
					"dir": dir,
					"t": 0.86,
					"dur": 0.86,
					"tick": 0.24,
					"dmg": base_dmg * 1.75
				}
				if fx != null:
					fx.spawn_dragon_tether(mouth_z, focus, 6.0, 0.92)
					fx.spawn_ring(focus, DRAGON_COL_CORE, 110.0, 0.5)
					fx.spawn_ring(mouth_z, DRAGON_COL_HI, 64.0, 0.34)
				shake_camera(0.1, 4.5)
			else:
				# Короткое нажатие: прямой луч пламени из пасти.
				var end_z: Vector2 = mouth_z + dir * 550.0
				if fx != null:
					fx.spawn_dragon_beam(mouth_z, end_z, 26.0, 0.36)
					fx.spawn_dragon_ring(mouth_z, dir.angle(), 78.0, 0.34)
					fx.spawn_shockwave(end_z, fcol, 112.0, 0.34)
					fx.spawn_ring(end_z, DRAGON_COL_CORE, 70.0, 0.30)
					fx.spawn_burst(end_z, DRAGON_COL_HI, 6, 210.0, 4.0)
				_hit_segment(mouth_z, end_z, 34.0, base_dmg * 1.55, "fire", 190.0, 0.0, 0.25, "fruit", true, false)
				_ignite_segment(mouth_z, end_z, 42.0, 3.5, base_dmg * 0.14)
				shake_camera(0.14, 9.0)
		"dragon_pincer":
			if caster.is_dragon_east_form():
				# East: огненный круговорот вокруг игрока, дракон раскручивается по орбите
				# и поднимается, затем резко и плавно бьёт вниз огненным столбом.
				var slam_pos: Vector2 = _clamp_aim_point(origin, dir, aim_point, 275.0, 0.76)
				var loop_dur: float = 0.90
				var loop_sign: float = 1.0 if dir.x >= 0.0 else -1.0
				caster.start_dragon_loop(origin, dir, loop_dur, slam_pos)
				dragon_fx.append({"t": 0.34, "type": "x_whirl", "pos": origin, "dir": dir, "sign": -loop_sign})
				dragon_fx.append({"t": loop_dur - 0.02, "type": "pincer_slam", "caster": caster, "pos": slam_pos, "dir": dir, "dmg": base_dmg * 2.40})
				if fx != null:
					fx.spawn_dragon_vortex(origin, 64.0, loop_dur + 0.04, DRAGON_COL_CORE, loop_sign)
					fx.spawn_ring(origin, fcol, 104.0, 0.34)
					fx.spawn_dragon_ring(slam_pos, dir.angle(), 92.0, 0.62)
					fx.spawn_burst(origin, DRAGON_COL_HI, 6, 190.0, 4.0)
				shake_camera(0.08, 4.0)
			else:
				# База/гибрид: удар когтями сверху и веер из 6 огненно-плазменных разрезов.
				var cpos: Vector2 = origin + dir * 150.0
				var perp_p: Vector2 = dir.orthogonal()
				var k: int = 0
				while k < 6:
					var kf: float = float(k) - 2.5
					var sa: float = dir.angle() + kf * 0.215
					var spos: Vector2 = cpos + perp_p * (kf * 15.0)
					if fx != null:
						fx.spawn_dragon_slash(spos, sa, 190.0 + float(k % 2) * 28.0, 13.0, 0.36, DRAGON_COL_HI if k % 2 == 0 else fcol)
					k += 1
				if fx != null:
					fx.spawn_dragon_claw(cpos, dir.angle(), 225.0, 9.0, Color("#FF9438"))
					fx.spawn_shockwave(cpos, fcol, 205.0, 0.40)
					fx.spawn_ring(origin + dir * 120.0, DRAGON_COL_CORE, 132.0, 0.34)
					fx.spawn_burst(cpos, fcol, 8, 260.0, 4.5)
				_hit_cone(origin, dir, 245.0, 0.92, base_dmg * 1.85, "fire", 280.0, 0.0, 0.35, "fruit", true, false)
				_ignite_cone(origin, dir, 245.0, 0.92, 3.5, base_dmg * 0.17)
				shake_camera(0.16, 10.0)
		"dragon_downfall":
			if caster.is_dragon_east_form():
				# East: дракон тихонько кружит и поднимается вверх, вокруг по кругу
				# вскипают золотые лучи и фиолетовые молнии; финал — фиолетовый
				# искрящийся взрыв с экранной вспышкой.
				var rise_dur: float = 2.35
				caster.start_dragon_rise(origin, dir, rise_dur)
				var boil_base: float = rng.randf_range(0.0, TAU)
				var bi: int = 0
				while bi < 9:
					var ba: float = boil_base + TAU * float(bi) / 9.0
					var bpos: Vector2 = origin + Vector2(cos(ba), sin(ba)) * 96.0
					dragon_fx.append({"t": 0.22 + float(bi) * 0.155, "type": "c_boil", "pos": bpos, "dmg": base_dmg * 0.42, "idx": bi})
					bi += 1
				dragon_fx.append({"t": rise_dur - 0.10, "type": "c_final", "pos": origin, "caster": caster, "dmg": base_dmg * 2.20})
				if fx != null:
					fx.spawn_ring(origin, fcol, 112.0, 0.42)
					fx.spawn_dragon_ring(origin, dir.angle(), 88.0, 0.46)
					fx.spawn_burst(origin, DRAGON_COL_HI, 6, 180.0, 4.0)
				shake_camera(0.08, 4.0)
			else:
				# Огненный диск уходит вверх за край, затем диагональные метеоры и финальный взрыв.
				var dfocus: Vector2 = _clamp_aim_point(origin, dir, aim_point, 520.0, 0.68)
				if fx != null:
					fx.spawn_dragon_disc(dfocus + Vector2(0.0, -18.0), DRAGON_COL_HI, 42.0, 0.95)
					fx.spawn_ring(dfocus, DRAGON_COL_CORE, 122.0, 0.42)
					# Долгий телеграф зоны падения, пока диск уходит за верхний край.
					fx.spawn_ring(dfocus, DRAGON_COL_HI, 208.0, 1.48)
					fx.spawn_burst(dfocus, fcol, 8, 200.0, 4.0)
				var mi: int = 0
				while mi < 5:
					var moff: Vector2 = Vector2((float(mi) - 2.0) * 46.0, (float(mi % 3) - 1.0) * 34.0) + Vector2(cos(float(mi) * 1.7), sin(float(mi) * 2.1)) * 34.0
					var mside: float = -1.0 if mi % 2 == 0 else 1.0
					dragon_fx.append({"t": 0.48 + float(mi) * 0.12, "type": "meteor_spawn", "pos": dfocus + moff, "dmg": base_dmg * 0.72, "side": mside})
					mi += 1
				dragon_fx.append({"t": 1.58, "type": "downfall_final", "pos": dfocus, "dmg": base_dmg * 1.95})
				shake_camera(0.10, 4.0)
		"dragon_evolution":
			# Императивная эволюция V: восходящая трансформация раскрывает небесный портал,
			# золотой столб и крылья; в East молнии запаздывают и уклонимы. Повторное V
			# возвращает предыдущую форму без молний и урона.
			var before_form: int = caster.dragon_form
			var new_form: int = caster.perform_dragon_evolution(origin, dir)
			var rising: bool = new_form > before_form
			if rising:
				var is_east: bool = new_form == Player.FORM_EAST
				if fx != null:
					fx.spawn_dragon_beam(origin + Vector2(0.0, 44.0), origin + Vector2(0.0, -440.0 if is_east else -310.0), 28.0 if is_east else 18.0, 0.46)
					fx.spawn_dragon_portal(origin + Vector2(0.0, -282.0), 168.0 if is_east else 96.0, 1.20 if is_east else 0.82)
					fx.spawn_dragon_wings(origin + Vector2(0.0, -18.0), dir, 102.0 if is_east else 76.0, 0.64 if is_east else 0.46)
					fx.spawn_ring(origin, DRAGON_COL_CORE, 152.0 if is_east else 112.0, 0.48)
					fx.spawn_ring(origin + Vector2(0.0, -46.0), DRAGON_COL_HI, 118.0, 0.42)
					var ring_n: int = 3 if is_east else 2
					var ri: int = 0
					while ri < ring_n:
						fx.spawn_dragon_ring(origin + Vector2(0.0, -24.0 - 34.0 * float(ri)), 0.0, 96.0 + float(ri) * 18.0, 0.34 + float(ri) * 0.05)
						ri += 1
					fx.spawn_burst(origin + Vector2(0.0, -12.0), DRAGON_COL_CORE, 8, 280.0, 4.4)
				var bolt_count: int = 7 if is_east else 5
				var base_ang: float = rng.randf_range(0.0, TAU)
				var bi: int = 0
				while bi < bolt_count:
					var ba: float = base_ang + TAU * float(bi) / float(bolt_count) + rng.randf_range(-0.12, 0.12)
					var brad: float = 108.0 + rng.randf_range(0.0, 95.0)
					var bp: Vector2 = origin + Vector2(cos(ba), sin(ba) * 0.72) * brad
					if is_east:
						dragon_fx.append({"t": 0.54 + float(bi % 3) * 0.12 + float(bi) * 0.04, "type": "evo_strike", "pos": bp, "dmg": base_dmg * 1.05})
						if fx != null:
							fx.spawn_ring(bp, DRAGON_COL_CORE, 62.0, 0.66)
							fx.spawn_ring(bp, DRAGON_COL_HI, 40.0, 0.66)
					else:
						if fx != null:
							fx.spawn_dragon_lightning(bp, 340.0 + rng.randf_range(0.0, 90.0), 8.0, 0.30, DRAGON_COL_HI)
						_hit_circle(bp, 56.0, base_dmg * 0.85, "fire", 180.0, 0.0, 0.30, "fruit", true, false)
					bi += 1
				if fx != null:
					fx.spawn_ring(origin, DRAGON_COL_HI, 124.0, 0.40)
					fx.spawn_ring(origin, DRAGON_COL_CORE, 82.0, 0.34)
					fx.spawn_burst(origin, DRAGON_COL_CORE, 6, 220.0, 4.2)
				shake_camera(0.18, 9.0)
			elif before_form != new_form:
				# Возврат к предыдущей форме: только гаснущее кольцо, без урона и траты Fury.
				if fx != null:
					fx.spawn_ring(origin, DRAGON_COL_HI, 92.0, 0.34)
					fx.spawn_burst(origin + Vector2(0.0, -16.0), DRAGON_COL_CORE, 5, 170.0, 3.8)
				shake_camera(0.06, 4.0)
			else:
				if fx != null:
					fx.spawn_ring(origin, DRAGON_COL_HI, 70.0, 0.28)
				shake_camera(0.04, 3.0)
		"dragon_soar":
			# Draconic Soar: база/гибрид — крылатый рывок с захватом; East — волновой полёт с кратером.
			if caster.is_dragon_east_form():
				var end_e: Vector2 = _clamp_aim_point(origin, dir, aim_point, 460.0, 0.78)
				# Шлейф и послеобразы теперь рождаются по мере полёта (в _process_dragon_soar),
				# а не статично в момент каста.
				caster.start_dragon_soar(origin, end_e, 0.36, true, dir)
				if fx != null:
					fx.spawn_ring(origin, fcol, 112.0, 0.30)
					fx.spawn_dragon_ring(origin, dir.angle(), 86.0, 0.34)
					fx.spawn_burst(origin, DRAGON_COL_HI, 6, 220.0, 4.0)
			else:
				var end_b: Vector2 = _clamp_aim_point(origin, dir, aim_point, 460.0, 0.78)
				var grab_target: Enemy = _nearest_enemy(end_b, 135.0)
				if grab_target == null:
					var cand: Enemy = _nearest_enemy(origin, 460.0)
					if cand != null:
						var to_g: Vector2 = cand.global_position - origin
						if to_g.length() > 40.0 and to_g.normalized().dot(dir) > 0.55:
							grab_target = cand
							end_b = cand.global_position
				caster.start_dragon_soar(origin, end_b, 0.34, false, dir)
				if fx != null:
					var ai_b: int = 1
					while ai_b <= 3:
						fx.spawn_afterimage(origin.lerp(end_b, float(ai_b) / 4.0), dir, DRAGON_COL_HI, 0.24)
						ai_b += 1
					fx.spawn_ring(origin, fcol, 100.0, 0.30)
					fx.spawn_burst(origin, DRAGON_COL_HI, 6, 200.0, 4.0)
				if grab_target != null and is_instance_valid(grab_target) and not grab_target.dead:
					var gdmg: float = base_dmg * 1.45
					grab_target.take_damage(gdmg, "fire", Vector2.ZERO, 0.0, 0.45, "fruit", false, true)
					grab_target.apply_burn(3.0, gdmg * 0.16)
					caster.add_fury(2.5)
					if fx != null:
						fx.spawn_dragon_claw(grab_target.global_position, dir.angle(), 122.0, 9.0, Color("#FF9438"))
						fx.spawn_ring(end_b, DRAGON_COL_CORE, 92.0, 0.30)
					if hud != null:
						hud.toast("Захват цели: +2.5% Fury")


func on_dragon_soar_end(caster: Player, end_pos: Vector2, east: bool, dir: Vector2) -> void:
	if caster == null or not is_instance_valid(caster) or caster.dead:
		return
	var dmg: float = 24.0 + float(caster.level) * 1.75 + float(int(caster.stats.get("fruit", 1))) * 3.4 + caster.get_fruit_mastery(Player.DRAGON_ID) * 0.16
	if caster.aura_active:
		dmg *= 1.2
	if east:
		if fx != null:
			fx.spawn_dragon_crater(end_pos, 150.0)
			fx.spawn_dragon_claw(end_pos, dir.angle(), 195.0, 9.0, DRAGON_COL_HI)
		_hit_circle(end_pos, 155.0, dmg * 1.95, "fire", 320.0, 0.0, 0.50, "fruit", true, false)
		_ignite_circle(end_pos, 170.0, 4.0, dmg * 0.12)
		shake_camera(0.22, 13.0)
	else:
		if fx != null:
			fx.spawn_shockwave(end_pos, DRAGON_COL_HI, 126.0, 0.40)
			fx.spawn_ring(end_pos, DRAGON_COL_CORE, 96.0, 0.30)
			fx.spawn_burst(end_pos, DRAGON_COL_HI, 7, 240.0, 4.2)
		_hit_circle(end_pos, 112.0, dmg * 1.50, "fire", 260.0, 0.0, 0.25, "fruit", true, false)
		_ignite_circle(end_pos, 120.0, 3.0, dmg * 0.12)
		shake_camera(0.14, 8.0)


func _update_dragon_fx(delta: float) -> void:
	if not dragon_channel.is_empty():
		_update_dragon_channel(delta)
	var i: int = dragon_fx.size() - 1
	while i >= 0:
		var ev: Dictionary = dragon_fx[i]
		var nt: float = float(ev.get("t", 0.0)) - delta
		ev["t"] = nt
		if nt <= 0.0:
			dragon_fx.remove_at(i)
			_fire_dragon_event(ev)
		i -= 1


func _update_dragon_channel(delta: float) -> void:
	var caster: Player = dragon_channel.get("caster") as Player
	if caster == null or not is_instance_valid(caster) or caster.dead or caster.in_boat:
		dragon_channel = {}
		return
	var focus: Vector2 = dragon_channel["focus"] as Vector2
	var dir: Vector2 = dragon_channel["dir"] as Vector2
	var mouth: Vector2 = _dragon_mouth(caster)
	# Спирали стягивают врагов к фокусу.
	var pi: int = enemies.size() - 1
	while pi >= 0:
		var e: Enemy = enemies[pi]
		pi -= 1
		if not is_instance_valid(e) or e.dead:
			continue
		var to_f: Vector2 = focus - e.global_position
		var d_f: float = to_f.length()
		if d_f <= 330.0 and d_f > 16.0:
			e.global_position = e.global_position.move_toward(focus, 270.0 * delta)
	var tick_t: float = float(dragon_channel.get("tick", 0.0)) - delta
	if tick_t <= 0.0:
		tick_t = 0.24
		var tick_dmg: float = float(dragon_channel.get("dmg", 10.0)) * 0.22
		_hit_circle(focus, 175.0, tick_dmg, "fire", 0.0, 0.0, 0.0, "fruit", true, false)
		_ignite_circle(focus, 185.0, 1.2, tick_dmg * 0.4)
		if fx != null:
			var dur_ch: float = maxf(0.1, float(dragon_channel.get("dur", 0.86)))
			var prog_ch: float = clampf(1.0 - float(dragon_channel.get("t", 0.86)) / dur_ch, 0.0, 1.0)
			fx.spawn_dragon_ring(focus, dir.angle(), 62.0 + 84.0 * prog_ch, 0.30)
			fx.spawn_spark(focus, DRAGON_COL_CORE, 3.8, 0.26)
	dragon_channel["tick"] = tick_t
	var t_left: float = float(dragon_channel.get("t", 0.0)) - delta
	dragon_channel["t"] = t_left
	if t_left <= 0.0:
		var finish_dmg: float = float(dragon_channel.get("dmg", 10.0))
		dragon_channel = {}
		if not caster.dead and is_instance_valid(caster):
			var fm: Vector2 = _dragon_mouth(caster)
			var beam_end: Vector2 = focus
			if fm.distance_to(beam_end) < 180.0:
				beam_end = fm + dir * 240.0
			if fx != null:
				fx.spawn_dragon_beam(fm, beam_end, 40.0, 0.42)
				fx.spawn_dragon_ring(fm, dir.angle(), 88.0, 0.44)
				fx.spawn_dragon_ring(beam_end, dir.angle(), 70.0, 0.36)
				fx.spawn_shockwave(beam_end, DRAGON_COL_HI, 175.0, 0.44)
				fx.spawn_burst(beam_end, DRAGON_COL_CORE, 8, 280.0, 4.6)
			_hit_circle(beam_end, 132.0, finish_dmg, "fire", 280.0, 0.0, 0.60, "fruit", true, false)
			_hit_segment(fm, beam_end, 42.0, finish_dmg * 0.85, "fire", 90.0, 0.0, 0.0, "fruit", true, false)
			_ignite_circle(beam_end, 150.0, 4.0, finish_dmg * 0.12)
			shake_camera(0.20, 12.0)


func _fire_dragon_event(ev: Dictionary) -> void:
	var et: String = String(ev.get("type", ""))
	var pos: Vector2 = ev.get("pos", Vector2.ZERO) as Vector2
	var dmg: float = float(ev.get("dmg", 0.0))
	match et:
		"x_whirl":
			# Второй, более тугой вихрь в середине раскрутки дракона.
			var wsign: float = float(ev.get("sign", 1.0))
			if fx != null:
				fx.spawn_dragon_vortex(pos, 42.0, 0.46, DRAGON_COL_HI, wsign)
				fx.spawn_ring(pos, DRAGON_COL_CORE, 74.0, 0.30)
				fx.spawn_burst(pos, DRAGON_COL_HI, 6, 210.0, 4.0)
		"pincer_slam":
			var caster: Player = ev.get("caster") as Player
			if caster == null or not is_instance_valid(caster) or caster.dead:
				return
			# Позицию дракон уже плавно занял орбитой и сламом — телепорт не нужен.
			var sdir: Vector2 = ev.get("dir", Vector2.RIGHT) as Vector2
			if fx != null:
				fx.spawn_dragon_crater(pos, 165.0)
				# Красно-оранжевый вертикальный столб пламени в точке удара.
				fx.spawn_dragon_pillar(pos, DRAGON_COL_HI, 310.0, 46.0, 0.44)
				fx.spawn_dragon_pillar(pos, DRAGON_COL_CORE, 230.0, 20.0, 0.34)
				fx.spawn_dragon_slash(pos, 0.0, 285.0, 28.0, 0.44, DRAGON_COL_HI)
				fx.spawn_dragon_slash(pos, PI, 285.0, 28.0, 0.44, DRAGON_COL_HI)
				fx.spawn_dragon_ring(pos, 0.0, 172.0, 0.44)
				fx.spawn_shockwave(pos, DRAGON_COL_HI, 255.0, 0.46)
				fx.spawn_dragon_claw(pos, sdir.angle(), 225.0, 9.0, DRAGON_COL_HI)
				fx.spawn_burst(pos, DRAGON_COL_CORE, 10, 330.0, 4.8)
				# Дым и разлетающиеся золотые искры от удара о землю.
				fx.spawn_burst(pos, Color("#4A3E46"), 6, 150.0, 6.0)
				var st_i: int = 0
				while st_i < 4:
					var st_a: float = TAU * float(st_i) / 4.0 + 0.5
					fx.spawn_dragon_star(pos + Vector2(cos(st_a), sin(st_a)) * 52.0, DRAGON_COL_CORE if st_i % 2 == 0 else DRAGON_COL_HI, 10.0 + float(st_i % 2) * 4.0, 0.46 + float(st_i) * 0.05)
					st_i += 1
			_hit_circle(pos, 188.0, dmg, "fire", 360.0, 0.0, 0.70, "fruit", true, false)
			_ignite_circle(pos, 198.0, 4.0, dmg * 0.12)
			shake_camera(0.26, 14.0)
			hitstop(0.05)
		"c_boil":
			# Кипящая вспышка по кругу: золотой луч, фиолетовая молния, оранжевые кольца.
			var bidx: int = int(ev.get("idx", 0))
			if fx != null:
				fx.spawn_dragon_pillar(pos, Color("#FFD86A"), 290.0 + float(bidx % 3) * 44.0, 9.0 + float(bidx % 2) * 4.0, 0.46)
				fx.spawn_dragon_lightning(pos, 250.0 + float(bidx % 4) * 32.0, 6.0, 0.30, Color("#B78CFF"))
				fx.spawn_ring(pos, Color("#FF8A32"), 88.0, 0.36)
				fx.spawn_ring(pos, Color("#FFD86A"), 52.0, 0.30)
				fx.spawn_spark(pos, Color("#C9A8FF"), 4.0, 0.34)
				if bidx % 2 == 0:
					fx.spawn_burst(pos, Color("#FF9E3A"), 5, 260.0, 4.0)
				else:
					fx.spawn_burst(pos, Color("#B78CFF"), 5, 240.0, 3.8)
			_hit_circle(pos, 74.0, dmg, "fire", 160.0, 0.0, 0.25, "fruit", true, false)
			_ignite_circle(pos, 80.0, 3.0, dmg * 0.16)
			shake_camera(0.06, 4.5)
		"c_final":
			# Финал C East: фиолетово-белая вспышка на весь экран, звезда, осколки,
			# облако, золотые искры и фиолетовые молнии-дуги.
			if fx != null:
				fx.spawn_dragon_purple_burst(pos, 228.0, 0.95)
				fx.spawn_dragon_crater(pos, 185.0)
				fx.spawn_ring(pos, Color("#B78CFF"), 248.0, 0.62)
				fx.spawn_ring(pos, Color("#FFFFFF"), 172.0, 0.48)
				fx.spawn_shockwave(pos, Color("#8A5CFF"), 292.0, 0.56)
				var li: int = 0
				while li < 5:
					var la: float = TAU * float(li) / 5.0 + rng.randf_range(-0.25, 0.25)
					var lp: Vector2 = pos + Vector2(cos(la), sin(la) * 0.82) * rng.randf_range(84.0, 152.0)
					fx.spawn_dragon_lightning(lp, 320.0 + rng.randf_range(0.0, 80.0), 9.0, 0.34, Color("#B78CFF"))
					li += 1
				fx.spawn_burst(pos, Color("#FFD86A"), 12, 360.0, 4.8)
				var fsi: int = 0
				while fsi < 8:
					var fsa: float = TAU * float(fsi) / 8.0 + 0.2
					var fsp: Vector2 = pos + Vector2(cos(fsa), sin(fsa)) * rng.randf_range(40.0, 132.0)
					fx.spawn_dragon_star(fsp, Color("#FFE27A") if fsi % 2 == 0 else Color("#D0B8FF"), rng.randf_range(10.0, 16.0), rng.randf_range(0.55, 0.90))
					fsi += 1
			if hud != null:
				hud.screen_flash(Color(0.76, 0.58, 1.0, 0.86), 0.34)
			_hit_circle(pos, 235.0, dmg, "fire", 320.0, 0.0, 0.85, "fruit", true, false)
			_ignite_circle(pos, 248.0, 5.0, dmg * 0.14)
			shake_camera(0.36, 17.0)
			hitstop(0.055)
		"meteor_spawn":
			var mside_e: float = float(ev.get("side", -1.0))
			var mstart: Vector2 = pos + Vector2(mside_e * 540.0, -780.0)
			if fx != null:
				fx.spawn_dragon_meteor(mstart, pos, DRAGON_COL_HI, 16.0, 0.44)
			dragon_fx.append({"t": 0.44, "type": "meteor_hit", "pos": pos, "dmg": dmg})
		"meteor_hit":
			if fx != null:
				fx.spawn_dragon_crater(pos, 72.0)
				fx.spawn_burst(pos, DRAGON_COL_CORE, 5, 220.0, 3.8)
			_hit_circle(pos, 105.0, dmg, "fire", 220.0, 0.0, 0.25, "fruit", true, false)
			_ignite_circle(pos, 110.0, 3.2, dmg * 0.15)
			shake_camera(0.08, 6.0)
		"downfall_final":
			if fx != null:
				fx.spawn_dragon_crater(pos, 150.0)
				fx.spawn_ring(pos, DRAGON_COL_CORE, 205.0, 0.55)
				fx.spawn_shockwave(pos, DRAGON_COL_HI, 250.0, 0.50)
				fx.spawn_burst(pos, DRAGON_COL_HI, 8, 330.0, 5.0)
				var si: int = 0
				while si < 8:
					var sa: float = TAU * float(si) / 8.0 + 0.25
					var spos: Vector2 = pos + Vector2(cos(sa), sin(sa)) * rng.randf_range(26.0, 86.0)
					fx.spawn_dragon_star(spos, DRAGON_COL_CORE if si % 2 == 0 else DRAGON_COL_HI, rng.randf_range(9.0, 15.0), rng.randf_range(0.55, 0.90))
					si += 1
			_hit_circle(pos, 205.0, dmg, "fire", 360.0, 0.0, 0.75, "fruit", true, false)
			_ignite_circle(pos, 220.0, 4.5, dmg * 0.12)
			shake_camera(0.30, 15.0)
		"evo_strike":
			if fx != null:
				fx.spawn_dragon_lightning(pos, 385.0, 10.0, 0.30, Color("#FF9438"))
				fx.spawn_ring(pos, DRAGON_COL_CORE, 74.0, 0.30)
				fx.spawn_burst(pos, DRAGON_COL_HI, 5, 220.0, 3.8)
			_hit_circle(pos, 64.0, dmg, "fire", 240.0, 0.0, 0.40, "fruit", true, false)
			_ignite_circle(pos, 70.0, 3.0, dmg * 0.14)
			shake_camera(0.08, 5.0)


# ---------------------------------------------------------------------------
# Процедурная отрисовка мира
# ---------------------------------------------------------------------------

func _draw_ellipse_poly(center: Vector2, rx: float, ry: float, color: Color, steps: int = 22) -> void:
	if _ellipse_buf.size() != steps:
		_ellipse_buf.resize(steps)
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		_ellipse_buf[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	draw_colored_polygon(_ellipse_buf, color)

func _draw() -> void:
	if islands_list.is_empty():
		return
	var view_center: Vector2 = camera.global_position if camera != null else (player.global_position if player != null else Vector2.ZERO)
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
		var ice_col: Color = ICE_BASE_COL
		ice_col.a = 0.5 + 0.38 * minf(1.0, life_ratio * 3.0)
		_draw_ellipse_poly(pp, pr, pr * 0.72, ice_col, 12)
		var core: Color = ICE_CORE_COL
		core.a = 0.85
		_draw_ellipse_poly(pp + Vector2(-pr * 0.12, -pr * 0.1), pr * 0.56, pr * 0.38, core, 12)
		var crack: Color = ICE_CRACK_COL
		crack.a = 0.75
		draw_line(pp + Vector2(-pr * 0.5, 0.0), pp + Vector2(pr * 0.15, pr * 0.1), crack, 2.0, false)
		draw_line(pp + Vector2(pr * 0.15, pr * 0.1), pp + Vector2(pr * 0.46, -pr * 0.16), crack, 2.0, false)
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
	var pal: Dictionary = _pal_cache if not _pal_cache.is_empty() else WorldData.palette()
	# Единый процедурный рендерер плода: squircle, тень, глянец, черенок и аура редкости.
	FruitVisuals.draw_fruit_icon(self, fid, pos + Vector2(0.0, -10.0 + bob), 56.0, world_time + phase)
	var label: String = String(fd.get("name", "Плод"))
	var f: Font = ThemeDB.fallback_font
	var tw: float = float(_pickup_tw_cache.get(fid, 0.0))
	if tw <= 0.0:
		tw = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x + 22.0
		_pickup_tw_cache[fid] = tw
	var box_rect: Rect2 = Rect2(pos.x - tw * 0.5, pos.y - 74.0 + bob, tw, 24.0)
	if _pickup_sb != null:
		_pickup_sb.bg_color = pal["card"] as Color
		draw_style_box(_pickup_sb, box_rect)
	else:
		draw_rect(box_rect, pal["card"] as Color)
	draw_string(f, Vector2(box_rect.position.x, box_rect.position.y + 16.0), label, HORIZONTAL_ALIGNMENT_CENTER, tw, 12, pal["text"] as Color)


