class_name NetManager
extends Node2D

## Онлайн-модуль Sable Fruits на Godot 4 MultiplayerAPI (ENet / WebSocket):
## хост/вход по IP:порт или коду комнаты, синхронизация позиции, чубрика,
## активного слота, ударов/скиллов, PvP и чата на 15 Гц с интерполяцией.
## Оффлайн по умолчанию: 3 живых NPC-соперника «Охотник морей», PvP-пилюля
## с 5-секундным отсчётом, выключение через 8 с после боя, раздельные
## Баунти (Пираты) / Честь (Моряки), звания, бонус 0..+20%, чат и облачка.

const SYNC_RATE := 15.0
const PVP_COUNTDOWN := 5.0
const PVP_COMBAT_LINGER := 8.0
const SPEECH_TIME := 3.5
const NET_PORT_DEFAULT := 29100
const RIVAL_SLEEP_DIST := 1600.0
const RIVAL_IDLE_LINES := [
	"Осматриваю берег...",
	"Говорят, у причала хороший улов.",
	"Разомнусь-ка немного.",
	"Море сегодня спокойное.",
]
const RIVAL_AMBUSH_LINES := [
	"А ну, дерись!",
	"Стой, это мои воды!",
	"Проверим, чего ты стоишь!",
	"Вызываю на бой!",
]

var game: SkySeaMain = null
var time: float = 0.0
var online: bool = false
var is_host: bool = false
var port: int = NET_PORT_DEFAULT
var room_code: String = ""
var local_peer_id: int = 1
var world_connecting: bool = false
var world_timeout: float = 0.0
var world_address: String = ""
var _offline_notice_shown: bool = false

var rivals: Array[Dictionary] = []
var remote_players: Dictionary = {}

var player_pvp_active: bool = false
var player_pvp_countdown: float = 0.0
var combat_time_left: float = 0.0
var duel_wins: int = 0
var duel_total: int = 3
var bounty: int = 0
var honor: int = 0

var chat_lines: Array[Dictionary] = []
var active_chat_tab: String = "general"
var player_speech: String = ""
var player_speech_until: float = 0.0
var rival_speech: Dictionary = {}
var _sync_timer: float = 0.0
var _redraw_timer: float = 0.0
var _rival_ai_accum: float = 0.0
var _rival_alpha: float = 1.0
var _rival_fruit_keys: Array = []
var _rival_lod_timer: float = 0.0
var _pvp_hint_cd: float = 0.0
var _font: Font = null
var _sb_pill: StyleBoxFlat = null
var _sb_speech: StyleBoxFlat = null
var _sb_name: StyleBoxFlat = null
var _sb_hp_bg: StyleBoxFlat = null
var _sb_hp_fill: StyleBoxFlat = null
var _pill_sbs: Dictionary = {}

var _c_text: Color = Color("#F5F7FA")
var _c_pvp_bg: Color = Color("#B63C3C")
var _c_pill_dark: Color = Color("#232733")
var _c_card: Color = Color("#0A0B0E")
var _c_combat_bg: Color = Color("#3A1D1D")


func _ensure_styles() -> void:
	if _sb_pill != null:
		return
	_sb_pill = StyleBoxFlat.new()
	_sb_pill.set_corner_radius_all(8)
	_sb_pill.set_border_width_all(0)
	_sb_speech = StyleBoxFlat.new()
	_sb_speech.bg_color = Color("#0A0B0E")
	_sb_speech.set_corner_radius_all(12)
	_sb_speech.set_border_width_all(0)
	_sb_name = StyleBoxFlat.new()
	_sb_name.bg_color = Color("#0A0B0E")
	_sb_name.set_corner_radius_all(8)
	_sb_name.set_border_width_all(0)
	_sb_hp_bg = StyleBoxFlat.new()
	_sb_hp_bg.bg_color = Color("#232733")
	_sb_hp_bg.set_corner_radius_all(4)
	_sb_hp_bg.set_border_width_all(0)
	_sb_hp_fill = StyleBoxFlat.new()
	_sb_hp_fill.bg_color = Color("#FF7B7B")
	_sb_hp_fill.set_corner_radius_all(4)
	_sb_hp_fill.set_border_width_all(0)


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_ensure_styles()
	z_index = 12
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func setup(main_ref: SkySeaMain) -> void:
	game = main_ref
	if _font == null:
		_font = ThemeDB.fallback_font
	_spawn_rivals()
	set_process(true)
	queue_redraw()


func _spawn_rivals() -> void:
	rivals.clear()
	if game == null or game.player == null:
		return
	var ppos: Vector2 = game.player.global_position
	var offsets: Array[Vector2] = [Vector2(230.0, 70.0), Vector2(-210.0, 150.0), Vector2(120.0, -190.0)]
	var names: Array[String] = ["Охотник морей", "Охотник морей", "Охотник морей"]
	for i in range(3):
		var spawn_p: Vector2 = ppos + offsets[i]
		if game.has_method("nearest_safe_point"):
			spawn_p = game.nearest_safe_point(spawn_p, false)
		rivals.append({
			"id": i + 1,
			"net_id": -(i + 1),
			"name": names[i],
			"level": 2 + i,
			"pos": spawn_p,
			"prev_pos": spawn_p,
			"home": spawn_p,
			"dir": Vector2.RIGHT,
			"hero_id": "akari" if i % 2 == 1 else "izumi",
			"hp": 160.0 + float(i) * 45.0,
			"max_hp": 160.0 + float(i) * 45.0,
			"pvp_active": false,
			"pvp_countdown": 0.0,
			"attack_cd": 1.0,
			"attack_anim": 0.0,
			"combo": 0,
			"dead": false,
			"respawn": 0.0,
			"wander_t": float(i) * 1.7,
			"flash": 0.0,
			"rank": "Охотник морей",
			"sleep": false,
			"slot": "fight",
			"ai_state": "wander",
			"state_t": float(i) * 0.4,
			"target_pos": spawn_p,
			"fruit_id": "",
			"fruit_hold": 0.0,
			"stuck_t": 0.0,
			"ambush": false,
			"ambush_t": 0.0,
			"ambush_cd": 9.0 + float(i) * 6.0,
			"train_anim_t": 0.0,
			"enemy": null
		})


func _process(delta: float) -> void:
	time += delta
	if _pvp_hint_cd > 0.0:
		_pvp_hint_cd = maxf(0.0, _pvp_hint_cd - delta)
	if world_connecting:
		world_timeout -= delta
		if world_timeout <= 0.0:
			_fallback_offline()
	if game == null or game.player == null:
		return
	var p: Player = game.player
	if not game.game_started:
		return
	# --- PvP-пилюля: 5-секундный отсчёт ---
	if player_pvp_countdown > 0.0:
		player_pvp_countdown = maxf(0.0, player_pvp_countdown - delta)
		if player_pvp_countdown <= 0.0 and not player_pvp_active:
			player_pvp_active = true
			combat_time_left = PVP_COMBAT_LINGER
			if game.hud != null:
				game.hud.toast("PvP включён! Соперники рядом активировали ответный PvP")
				game.hud.queue_redraw()
	if player_pvp_active:
		if combat_time_left > 0.0:
			combat_time_left = maxf(0.0, combat_time_left - delta)
			if combat_time_left <= 0.0:
				player_pvp_active = false
				player_pvp_countdown = 0.0
				for r in rivals:
					r["pvp_active"] = false
					r["pvp_countdown"] = 0.0
				if game.hud != null:
					game.hud.toast("PvP выключен: 8 секунд без боя")
					game.hud.queue_redraw()
	# Речевое облачко игрока живёт 3.5 с.
	if player_speech != "" and time > player_speech_until:
		player_speech = ""
	# Спящий режим «Охотников морей» дальше 1600 px от камеры (проверка 4 раза/с).
	_rival_lod_timer -= delta
	if _rival_lod_timer <= 0.0:
		_rival_lod_timer = 0.25
		_update_rival_sleep()
	if not online:
		# ИИ «Охотников морей» считается на 15 Гц, а отрисовка интерполируется каждый кадр.
		var step_ai: float = 1.0 / SYNC_RATE
		_rival_ai_accum += delta
		if _rival_ai_accum >= step_ai:
			var adt: float = minf(_rival_ai_accum, 0.12)
			_update_rivals(adt)
			_rival_ai_accum = fmod(_rival_ai_accum, step_ai)
		_rival_alpha = clampf(_rival_ai_accum / step_ai, 0.0, 1.0)
	else:
		_rival_alpha = 1.0
	# --- Сетевая синхронизация 15 Гц ---
	_sync_timer += delta
	if _sync_timer >= 1.0 / SYNC_RATE:
		_sync_timer = 0.0
		if online and _has_peers():
			rpc_state.rpc(p.global_position, p.selected_hero, p.active_mode(), p.facing, player_pvp_active, p.combo_index)
	# Интерполяция удалённых игроков.
	for key in remote_players.keys():
		var rp: Dictionary = remote_players[key] as Dictionary
		var cur: Vector2 = rp.get("pos", Vector2.ZERO) as Vector2
		var tgt: Vector2 = rp.get("target_pos", cur) as Vector2
		var npos: Vector2 = cur.lerp(tgt, clampf(delta * 11.0, 0.0, 1.0))
		rp["pos"] = npos
		remote_players[key] = rp
	# Плавная перерисовка: если рядом есть бодрствующие соперники — каждый кадр,
	# чтобы интерполяция prev_pos -> pos шла в темпе экрана; иначе 15 Гц.
	var smooth_layer: bool = not online and _any_awake_rival_near()
	_redraw_timer -= delta
	if smooth_layer:
		if _redraw_timer <= 0.0:
			_redraw_timer = 1.0 / SYNC_RATE
			if not rival_speech.is_empty():
				for rkey in rival_speech.keys():
					var spd: Dictionary = rival_speech[rkey] as Dictionary
					if time >= float(spd.get("until", 0.0)):
						rival_speech.erase(rkey)
		if _layer_active():
			queue_redraw()
	elif _redraw_timer <= 0.0:
		_redraw_timer = 1.0 / SYNC_RATE
		if not rival_speech.is_empty():
			for rkey in rival_speech.keys():
				var spd: Dictionary = rival_speech[rkey] as Dictionary
				if time >= float(spd.get("until", 0.0)):
					rival_speech.erase(rkey)
		if _layer_active():
			queue_redraw()


## Есть ли что рисовать в слое соперников рядом с камерой (дальше 1600 px — спят).
func _layer_active() -> bool:
	if player_pvp_active or player_pvp_countdown > 0.0 or player_speech != "" or in_combat() or not rival_speech.is_empty():
		return true
	if not remote_players.is_empty():
		return true
	if game == null or game.player == null:
		return false
	var cam: Vector2 = _cam_pos()
	var lim_d2: float = (RIVAL_SLEEP_DIST + 140.0) * (RIVAL_SLEEP_DIST + 140.0)
	for r in rivals:
		if bool(r.get("dead", false)) or bool(r.get("sleep", false)):
			continue
		if _rpos(r).distance_squared_to(cam) <= lim_d2:
			return true
	return false


func _cam_pos() -> Vector2:
	if game != null and game.camera != null:
		return game.camera.global_position
	if game != null and game.player != null:
		return game.player.global_position
	return Vector2.ZERO


## Есть ли рядом с камерой бодрствующие соперники (для плавной перерисовки каждый кадр).
func _any_awake_rival_near() -> bool:
	if rivals.is_empty() or game == null or game.player == null:
		return false
	var cam: Vector2 = _cam_pos()
	var lim_d2: float = (RIVAL_SLEEP_DIST + 140.0) * (RIVAL_SLEEP_DIST + 140.0)
	for r in rivals:
		if bool(r.get("dead", false)) or bool(r.get("sleep", false)):
			continue
		if _rpos(r).distance_squared_to(cam) <= lim_d2:
			return true
	return false


## Спящий режим соперников: дальше 1600 px от камеры (гистерезис 120 px), проверка раз в 0.25 с.
func _update_rival_sleep() -> void:
	if game == null or game.player == null:
		return
	var cam: Vector2 = _cam_pos()
	var on_d2: float = RIVAL_SLEEP_DIST * RIVAL_SLEEP_DIST
	var off_d2: float = (RIVAL_SLEEP_DIST + 120.0) * (RIVAL_SLEEP_DIST + 120.0)
	var toggled: bool = false
	for r in rivals:
		var d2: float = _rpos(r).distance_squared_to(cam)
		var sleeping: bool = bool(r.get("sleep", false))
		if sleeping:
			if d2 <= on_d2:
				r["sleep"] = false
				r["prev_pos"] = _rpos(r)
				toggled = true
		elif d2 >= off_d2:
			r["sleep"] = true
			r["prev_pos"] = _rpos(r)
			toggled = true
	if toggled:
		queue_redraw()


func _has_peers() -> bool:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return false
	return not multiplayer.get_peers().is_empty()


# ---------------------------------------------------------------------------
# Единый общий мир: автоподключение и бесшовный офлайн-фолбэк
# ---------------------------------------------------------------------------

## Адрес общего мира берётся из ProjectSettings "sable/world_server" или env SABLE_WORLD_SERVER.
## Если сервера нет или он недоступен — мгновенно включается локальный режим с NPC-соперниками.
func auto_connect_world() -> void:
	if game == null:
		return
	var addr: String = OS.get_environment("SABLE_WORLD_SERVER").strip_edges()
	if addr == "":
		addr = String(ProjectSettings.get_setting("sable/world_server", "")).strip_edges()
	world_address = addr
	if addr == "":
		_fallback_offline()
		return
	var err: String = join_game(addr)
	if err != "":
		_fallback_offline()
		return
	world_connecting = true
	world_timeout = 2.5


func _fallback_offline() -> void:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer != null and not (peer is OfflineMultiplayerPeer):
		peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	is_host = false
	world_connecting = false
	world_timeout = 0.0
	room_code = ""
	remote_players.clear()
	if rivals.is_empty():
		_spawn_rivals()
	if not _offline_notice_shown:
		_offline_notice_shown = true
		add_chat("Система", "Общий мир: локальный режим — рядом NPC-соперники «Охотник морей»")
	queue_redraw()


# Онлайн: хост / вход / отключение
# ---------------------------------------------------------------------------

static func code_to_port(code: String) -> int:
	var digits: String = ""
	for i in range(code.length()):
		var ch: String = code.substr(i, 1)
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits == "":
		return NET_PORT_DEFAULT
	return NET_PORT_DEFAULT + (digits.to_int() % 900)


func port_to_code(p: int) -> String:
	return "%04d" % maxi(0, p - NET_PORT_DEFAULT + 1)


func host_game(wanted_port: int = NET_PORT_DEFAULT) -> String:
	disconnect_game()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: int = peer.create_server(wanted_port, 8)
	if err != OK:
		var ws: WebSocketMultiplayerPeer = WebSocketMultiplayerPeer.new()
		err = ws.create_server(wanted_port)
		if err != OK:
			return "Не удалось открыть комнату на порту %d" % wanted_port
		multiplayer.multiplayer_peer = ws
	else:
		multiplayer.multiplayer_peer = peer
	online = true
	is_host = true
	port = wanted_port
	room_code = port_to_code(wanted_port)
	local_peer_id = 1
	add_chat("Система", "Комната создана. Код: %s (порт %d)" % [room_code, wanted_port])
	return ""


func join_game(address: String, wanted_port: int = 0) -> String:
	disconnect_game()
	var addr: String = address.strip_edges()
	if addr == "":
		return "Введите IP:порт или код комнаты"
	if addr.begins_with("ws://") or addr.begins_with("wss://"):
		var ws: WebSocketMultiplayerPeer = WebSocketMultiplayerPeer.new()
		var werr: int = ws.create_client(addr)
		if werr != OK:
			return "Не удалось подключиться к WebSocket-серверу"
		multiplayer.multiplayer_peer = ws
		online = true
		is_host = false
		room_code = addr
		add_chat("Система", "Подключение к %s..." % addr)
		return ""
	var ip: String = addr
	var p: int = wanted_port
	if addr.find(":") >= 0:
		var parts: PackedStringArray = addr.split(":")
		ip = parts[0]
		if parts.size() > 1 and parts[1].is_valid_int():
			p = parts[1].to_int()
	elif p <= 0:
		if addr.is_valid_int():
			p = code_to_port(addr)
			ip = "127.0.0.1"
			room_code = addr
		else:
			ip = addr
			p = NET_PORT_DEFAULT
	if p <= 0:
		p = NET_PORT_DEFAULT
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: int = peer.create_client(ip, p)
	if err != OK:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		online = false
		return "Не удалось подключиться к %s:%d" % [ip, p]
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = false
	port = p
	if room_code == "":
		room_code = port_to_code(p)
	add_chat("Система", "Подключение к %s:%d..." % [ip, p])
	return ""


func disconnect_game() -> void:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer != null and not (peer is OfflineMultiplayerPeer):
		peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	is_host = false
	world_connecting = false
	world_timeout = 0.0
	remote_players.clear()
	player_pvp_active = false
	player_pvp_countdown = 0.0
	combat_time_left = 0.0


func _on_connected_to_server() -> void:
	local_peer_id = multiplayer.get_unique_id()
	world_connecting = false
	world_timeout = 0.0
	rivals.clear()
	add_chat("Система", "Общий мир Первого моря: подключено")
	if game != null and game.hud != null:
		game.hud.toast("Общий мир: вы вошли в Первое море")
		game.hud.queue_redraw()


func _on_connection_failed() -> void:
	_fallback_offline()


func _on_server_disconnected() -> void:
	_fallback_offline()


func _on_peer_connected(id: int) -> void:
	if is_host and game != null and game.player != null:
		var p: Player = game.player
		var nick: String = "Игрок %d" % id
		if game.accounts != null:
			nick = game.accounts.active_nick()
		rpc_welcome.rpc_id(id, nick, bounty, honor)
		add_chat("Система", "Игрок %d подключился" % id)


func _on_peer_disconnected(id: int) -> void:
	remote_players.erase(id)
	add_chat("Система", "Игрок %d отключился" % id)


@rpc("authority", "call_remote", "reliable")
func rpc_welcome(nick: String, host_bounty: int, host_honor: int) -> void:
	local_peer_id = multiplayer.get_unique_id()
	add_chat("Система", "Добро пожаловать, %s! Хост: Баунти %d / Честь %d" % [nick, host_bounty, host_honor])


@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_state(pos: Vector2, hero_id: String, active_slot: String, facing: Vector2, pvp: bool, combo: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var rp: Dictionary = remote_players.get(sender, {}) as Dictionary
	if rp.is_empty():
		rp = {"pos": pos, "target_pos": pos, "hero_id": hero_id, "slot": active_slot, "facing": facing, "pvp": pvp, "combo": combo, "name": "Игрок %d" % sender, "speech": "", "speech_until": 0.0}
	else:
		rp["target_pos"] = pos
		rp["hero_id"] = hero_id
		rp["slot"] = active_slot
		rp["facing"] = facing
		rp["pvp"] = pvp
		rp["combo"] = combo
	remote_players[sender] = rp


@rpc("any_peer", "call_remote", "reliable")
func rpc_chat(sender_name: String, text: String) -> void:
	var sid: int = multiplayer.get_remote_sender_id()
	add_chat(sender_name, text)
	var rp: Dictionary = remote_players.get(sid, {}) as Dictionary
	if not rp.is_empty():
		rp["name"] = sender_name
		rp["speech"] = text
		rp["speech_until"] = time + SPEECH_TIME
		remote_players[sid] = rp


@rpc("any_peer", "call_remote", "reliable")
func rpc_hit_fx(pos: Vector2, color: Color, radius: float, dmg: float) -> void:
	if game != null and game.fx != null:
		game.fx.spawn_ring(pos, color, radius, 0.32)
		game.fx.spawn_burst(pos, color, 10, 190.0)
		game.fx.spawn_damage(pos + Vector2(0.0, -40.0), dmg, Color("#FFE680"), false, true)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_damage(dmg: float, origin: Vector2) -> void:
	if game == null or game.player == null:
		return
	if not player_pvp_active or not can_pvp_at(game.player.global_position):
		return
	if game.is_peaceful_world(game.player.global_position):
		return
	combat_time_left = PVP_COMBAT_LINGER
	game.fx.spawn_damage(game.player.global_position + Vector2(0.0, -42.0), dmg, Color("#FF7B7B"), false)
	game.player.take_damage(dmg, origin)


# ---------------------------------------------------------------------------
# PvP: пилюля, мирная зона, соперники, победы, баунти/честь
# ---------------------------------------------------------------------------

func can_pvp_at(pos: Vector2) -> bool:
	if game == null:
		return false
	if game.has_method("is_peaceful_world") and game.is_peaceful_world(pos):
		return false
	return true


func toggle_player_pvp() -> void:
	if game == null or game.player == null:
		return
	if player_pvp_active:
		if combat_time_left > 0.0:
			if game.hud != null:
				game.hud.toast("Нельзя выключить PvP во время боя")
			return
		player_pvp_active = false
		player_pvp_countdown = 0.0
		if game.hud != null:
			game.hud.toast("PvP выключен")
		return
	if player_pvp_countdown > 0.0:
		player_pvp_countdown = 0.0
		if game.hud != null:
			game.hud.toast("Отсчёт PvP отменён")
		return
	if not can_pvp_at(game.player.global_position):
		if game.hud != null:
			game.hud.toast("Здесь мирная зона — PvP недоступен")
		return
	player_pvp_countdown = PVP_COUNTDOWN
	player_pvp_active = false
	# Ближайшие оффлайн-соперники отвечают встречным 5-секундным отсчётом.
	if not online:
		var ppos: Vector2 = game.player.global_position
		for r in rivals:
			if bool(r.get("dead", false)):
				continue
			if _rpos(r).distance_to(ppos) < 520.0:
				r["pvp_active"] = false
				r["pvp_countdown"] = PVP_COUNTDOWN
	if game.hud != null:
		game.hud.toast("PvP включится через 5 секунд...")
		game.hud.queue_redraw()


func player_pvp_status_text() -> String:
	if player_pvp_active:
		return "PvP"
	if player_pvp_countdown > 0.0:
		return "PvP через %d..." % int(ceil(player_pvp_countdown))
	return "PvP"


func in_combat() -> bool:
	return player_pvp_active and combat_time_left > 0.0


func combat_banner_text() -> String:
	if not in_combat() or game == null or game.player == null:
		return ""
	var who: String = "Баунти" if game.player.faction == "Пират" else "Честь"
	return "В бою — %s под угрозой" % who


func bounty_rank(value: int) -> String:
	if value >= 1500:
		return "Легенда океана"
	if value >= 800:
		return "Гроза морей"
	if value >= 350:
		return "Морской волк"
	if value >= 120:
		return "Пират-наёмник"
	if value >= 40:
		return "Юнга-пират"
	return "Новичок моря"


func honor_rank(value: int) -> String:
	if value >= 1500:
		return "Адмирал флота"
	if value >= 800:
		return "Капитан"
	if value >= 350:
		return "Штурман"
	if value >= 120:
		return "Матрос"
	if value >= 40:
		return "Вахтенный"
	return "Юнга"


func player_rank_title() -> String:
	if game == null or game.player == null:
		return "Новичок моря"
	if game.player.faction == "Пират":
		return bounty_rank(bounty)
	return honor_rank(honor)


func pvp_bonus() -> float:
	return clampf(float(bounty + honor) * 0.0001, 0.0, 0.20)


func pvp_bonus_percent() -> int:
	return int(round(pvp_bonus() * 100.0))


func _rpos(r: Dictionary) -> Vector2:
	return r.get("pos", Vector2.ZERO) as Vector2


## Интерполированная позиция для отрисовки: prev_pos -> pos по фазе 15 Гц тика ИИ.
func _rpos_draw(r: Dictionary) -> Vector2:
	var cur: Vector2 = r.get("pos", Vector2.ZERO) as Vector2
	var prev: Vector2 = r.get("prev_pos", cur) as Vector2
	if prev == cur:
		return cur
	if prev.distance_squared_to(cur) > 640000.0:
		return cur
	return prev.lerp(cur, _rival_alpha)


func _rival_say(r: Dictionary, text: String) -> void:
	var rid: int = int(r.get("id", 0))
	rival_speech[rid] = {"text": text, "until": time + SPEECH_TIME}


func _rival_fruit_pick() -> String:
	if _rival_fruit_keys.is_empty():
		_rival_fruit_keys = FruitData.fruits().keys()
	if _rival_fruit_keys.is_empty():
		return "whirlwind"
	return String(_rival_fruit_keys[randi() % _rival_fruit_keys.size()])


## Случайная достижимая точка на суше вокруг дома соперника.
func _rival_pick_ground(home: Vector2, rpos: Vector2) -> Vector2:
	for i in range(8):
		var ang: float = randf_range(-PI, PI)
		var rad: float = randf_range(140.0, 520.0)
		var pt: Vector2 = home + Vector2(cos(ang), sin(ang)) * rad
		if game.is_on_land(pt) and not game.is_peaceful_world(pt) and pt.distance_to(rpos) < 900.0:
			return pt
	for i in range(6):
		var ang2: float = randf_range(-PI, PI)
		var rad2: float = randf_range(60.0, 260.0)
		var pt2: Vector2 = home + Vector2(cos(ang2), sin(ang2)) * rad2
		if game.is_on_land(pt2):
			return pt2
	return home


## Шаг по суше с объездом воды/препятствий (без создания временных массивов).
func _rival_step(r: Dictionary, rpos: Vector2, dir: Vector2, spd: float, dt: float) -> Vector2:
	var step: float = spd * dt
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	var cand: Vector2 = rpos + d * step
	if game.is_on_land(cand):
		r["dir"] = d
		r["stuck_t"] = 0.0
		return cand
	for k in range(4):
		var ang: float = (0.85 + 0.75 * float(k)) * (1.0 if k % 2 == 0 else -1.0)
		var d2: Vector2 = d.rotated(ang)
		var c2: Vector2 = rpos + d2 * step
		if game.is_on_land(c2):
			r["dir"] = d2
			r["stuck_t"] = 0.0
			return c2
	r["stuck_t"] = float(r.get("stuck_t", 0.0)) + dt
	return rpos


func _rival_find_enemy(rpos: Vector2, max_d: float = 480.0) -> Enemy:
	if game == null:
		return null
	var best: Enemy = null
	var best_d2: float = max_d * max_d
	for e in game.enemies:
		if e == null or not is_instance_valid(e) or e.dead or e.is_boss:
			continue
		if e.hp <= e.max_hp * 0.16:
			continue
		var ep: Vector2 = e.global_position
		if game.is_peaceful_world(ep):
			continue
		var d2: float = ep.distance_squared_to(rpos)
		if d2 < best_d2:
			best_d2 = d2
			best = e
	return best


func _rival_choose_activity(r: Dictionary, rpos: Vector2, ppos: Vector2) -> void:
	var home: Vector2 = r.get("home", rpos) as Vector2
	var safe: bool = game.is_peaceful_world(rpos)
	var roll: float = randf()
	r["state_t"] = 0.0
	r["enemy"] = null
	if roll < 0.30 or (safe and roll < 0.66):
		r["ai_state"] = "wander"
		r["target_pos"] = _rival_pick_ground(home, rpos)
		if randf() < 0.28:
			_rival_say(r, RIVAL_IDLE_LINES[randi() % RIVAL_IDLE_LINES.size()])
	elif roll < 0.64:
		r["ai_state"] = "gather"
		r["target_pos"] = _rival_pick_ground(home, rpos)
		if randf() < 0.35:
			_rival_say(r, "Пойду поищу плоды…")
	elif not safe:
		var e: Enemy = _rival_find_enemy(rpos)
		if e != null and roll < 0.86:
			r["ai_state"] = "fight"
			r["enemy"] = e
			if randf() < 0.55:
				_rival_say(r, "Вижу врага — атакую!")
		else:
			r["ai_state"] = "train"
			r["train_anim_t"] = 0.0
			if randf() < 0.65:
				_rival_say(r, "Тренировка ударов!")
	else:
		r["ai_state"] = "wander"
		r["target_pos"] = _rival_pick_ground(home, rpos)


## Мирные занятия соперника: прогулка, сбор плодов, тренировка, бой с монстром.
func _rival_update_peace_ai(r: Dictionary, rpos: Vector2, ppos: Vector2, delta: float) -> Vector2:
	var state: String = String(r.get("ai_state", "wander"))
	var st: float = float(r.get("state_t", 0.0)) + delta
	r["state_t"] = st
	var home: Vector2 = r.get("home", rpos) as Vector2
	var lvl: int = int(r.get("level", 2))
	var spd: float = 150.0 + float(lvl) * 8.0
	if state == "train":
		if game.is_peaceful_world(rpos) or st >= 2.8:
			_rival_choose_activity(r, rpos, ppos)
			return rpos
		var ta: float = float(r.get("train_anim_t", 0.0)) + delta
		if ta >= 0.55:
			ta -= 0.55
			r["attack_anim"] = 0.28
			r["combo"] = (int(r.get("combo", 0)) + 1) % 3
			var fdir: Vector2 = r.get("dir", Vector2.RIGHT) as Vector2
			if fdir.length() < 0.1:
				fdir = Vector2.RIGHT
			fdir = fdir.normalized()
			if game.fx != null:
				game.fx.spawn_slash(rpos + fdir * 24.0, fdir.angle(), Color("#7CE8FF"), 74.0, 1.0, 0.2)
		r["train_anim_t"] = ta
		return rpos
	if state == "gather":
		var tgt: Vector2 = r.get("target_pos", rpos) as Vector2
		var to_t: Vector2 = tgt - rpos
		if to_t.length() <= 18.0 or st > 12.0 or float(r.get("stuck_t", 0.0)) > 1.2:
			var fid: String = _rival_fruit_pick()
			r["fruit_id"] = fid
			r["fruit_hold"] = 4.5
			r["stuck_t"] = 0.0
			r["slot"] = "fight"
			_rival_say(r, "Нашёл плод: %s!" % FruitData.fruit_name(fid))
			if game.fx != null:
				game.fx.spawn_burst(rpos + Vector2(0.0, -30.0), Color("#FFE680"), 6, 120.0)
			r["ai_state"] = "wander"
			r["state_t"] = 0.0
			r["target_pos"] = _rival_pick_ground(home, rpos)
			return rpos
		return _rival_step(r, rpos, to_t.normalized(), spd, delta)
	if state == "fight":
		var e: Enemy = r.get("enemy", null) as Enemy
		if e == null or not is_instance_valid(e) or e.dead or game.is_peaceful_world(rpos) or st > 14.0 or e.hp <= e.max_hp * 0.16 + 1.0:
			r["enemy"] = null
			_rival_choose_activity(r, rpos, ppos)
			return rpos
		var ep: Vector2 = e.global_position
		var to_e: Vector2 = ep - rpos
		var de: float = to_e.length()
		var edir: Vector2 = to_e / maxf(de, 0.001)
		if de > 62.0:
			return _rival_step(r, rpos, edir, spd + 12.0, delta)
		r["dir"] = edir
		if float(r.get("attack_cd", 0.0)) <= 0.0:
			r["attack_cd"] = 1.05
			r["attack_anim"] = 0.28
			r["combo"] = (int(r.get("combo", 0)) + 1) % 3
			if game.fx != null:
				game.fx.spawn_slash(rpos + edir * 24.0, edir.angle(), Color("#FFE680"), 78.0, 1.0, 0.2)
			var dmg_e: float = 5.0 + float(lvl) * 1.2
			var can_hit: float = e.hp - e.max_hp * 0.16
			if can_hit > 1.0:
				dmg_e = minf(dmg_e, can_hit)
				e.take_damage(dmg_e, "physical", edir * 40.0, 0.0, 0.0, "fight", false, false)
		return rpos
	# wander
	var wtgt: Vector2 = r.get("target_pos", rpos) as Vector2
	var to_w: Vector2 = wtgt - rpos
	if to_w.length() <= 16.0 or st > 11.0 or float(r.get("stuck_t", 0.0)) > 1.5:
		r["stuck_t"] = 0.0
		if randf() < 0.55:
			_rival_choose_activity(r, rpos, ppos)
		else:
			r["target_pos"] = _rival_pick_ground(home, rpos)
			r["state_t"] = 0.0
		return rpos
	return _rival_step(r, rpos, to_w.normalized(), spd, delta)


func _update_rivals(delta: float) -> void:
	if game == null or game.player == null:
		return
	var p: Player = game.player
	var ppos: Vector2 = p.global_position
	var p_safe: bool = game.is_peaceful_world(ppos)
	var p_can_fight: bool = not p.dead and not p.in_boat and not p.is_flying()
	for r in rivals:
		if bool(r.get("sleep", false)):
			continue
		if float(r.get("flash", 0.0)) > 0.0:
			r["flash"] = maxf(0.0, float(r.get("flash", 0.0)) - delta * 4.0)
		if float(r.get("attack_anim", 0.0)) > 0.0:
			r["attack_anim"] = maxf(0.0, float(r.get("attack_anim", 0.0)) - delta)
		if bool(r.get("dead", false)):
			r["respawn"] = float(r.get("respawn", 0.0)) - delta
			if float(r.get("respawn", 0.0)) <= 0.0:
				r["dead"] = false
				r["hp"] = float(r.get("max_hp", 160.0))
				var respawn_p: Vector2 = r.get("home", ppos) as Vector2
				r["prev_pos"] = respawn_p
				r["pos"] = respawn_p
				r["pvp_active"] = false
				r["pvp_countdown"] = 0.0
				r["ambush"] = false
				r["ambush_cd"] = 8.0
				r["ai_state"] = "wander"
				r["state_t"] = 0.0
				r["fruit_id"] = ""
				r["enemy"] = null
			continue
		if float(r.get("pvp_countdown", 0.0)) > 0.0:
			r["pvp_countdown"] = maxf(0.0, float(r.get("pvp_countdown", 0.0)) - delta)
			if float(r.get("pvp_countdown", 0.0)) <= 0.0:
				r["pvp_active"] = true
		if float(r.get("fruit_hold", 0.0)) > 0.0:
			r["fruit_hold"] = maxf(0.0, float(r.get("fruit_hold", 0.0)) - delta)
			if float(r.get("fruit_hold", 0.0)) <= 0.0:
				r["fruit_id"] = ""
		if float(r.get("attack_cd", 0.0)) > 0.0:
			r["attack_cd"] = maxf(0.0, float(r.get("attack_cd", 0.0)) - delta)
		if float(r.get("ambush_cd", 0.0)) > 0.0:
			r["ambush_cd"] = maxf(0.0, float(r.get("ambush_cd", 0.0)) - delta)
		var rpos: Vector2 = _rpos(r)
		var rdir: Vector2 = r.get("dir", Vector2.RIGHT) as Vector2
		var to_p: Vector2 = ppos - rpos
		var dist: float = to_p.length()
		var r_safe: bool = game.is_peaceful_world(rpos)
		var hostile_ok: bool = p_can_fight and not p_safe and not r_safe
		# Редкое нападение/вызов на бой, если игрок и соперник вне мирной зоны.
		if not p_safe and not r_safe and not bool(r.get("ambush", false)) and not bool(r.get("pvp_active", false)) and float(r.get("ambush_cd", 0.0)) <= 0.0:
			if hostile_ok and dist < 420.0 and dist > 40.0:
				r["ambush"] = true
				r["ambush_t"] = 6.0
				r["state_t"] = 0.0
				_rival_say(r, RIVAL_AMBUSH_LINES[randi() % RIVAL_AMBUSH_LINES.size()])
			else:
				r["ambush_cd"] = randf_range(0.8, 1.8)
		if bool(r.get("ambush", false)):
			r["ambush_t"] = float(r.get("ambush_t", 0.0)) - delta
			if float(r.get("ambush_t", 0.0)) <= 0.0 or not hostile_ok or dist > 620.0:
				r["ambush"] = false
				r["ambush_cd"] = randf_range(18.0, 35.0)
				r["ai_state"] = "wander"
				r["state_t"] = 0.0
		var rival_pvp: bool = bool(r.get("pvp_active", false)) and player_pvp_active and not r_safe and not p_safe
		var hostile: bool = rival_pvp or bool(r.get("ambush", false))
		if hostile:
			# Соперник преследует игрока и бьёт (PvP или внезапный вызов на бой).
			if dist > 4.0:
				rdir = to_p / dist
				if dist > 74.0:
					rpos = _rival_step(r, rpos, rdir, 136.0, delta)
				else:
					r["dir"] = rdir
			if dist < 92.0 and float(r.get("attack_cd", 0.0)) <= 0.0:
				r["attack_cd"] = 1.15
				r["attack_anim"] = 0.28
				r["combo"] = (int(r.get("combo", 0)) + 1) % 3
				if rival_pvp:
					combat_time_left = PVP_COMBAT_LINGER
				var dmg: float = (11.0 + float(r.get("level", 2)) * 1.7) * (1.0 + pvp_bonus() * 0.5)
				game.fx.spawn_slash(rpos + rdir * 22.0, rdir.angle(), Color("#FF8A72"), 88.0, 1.15, 0.22)
				p.take_damage(dmg, rpos)
		else:
			rpos = _rival_update_peace_ai(r, rpos, ppos, delta)
		r["prev_pos"] = _rpos(r)
		r["pos"] = rpos
		# Автовыключение PvP соперника, если бой затих.
		if bool(r.get("pvp_active", false)) and (not player_pvp_active or combat_time_left <= 0.0):
			if combat_time_left <= 0.5:
				r["pvp_active"] = false


func hit_rivals_circle(center: Vector2, radius: float, damage: float, source_slot: String) -> bool:
	var any: bool = false
	for r in rivals:
		if bool(r.get("dead", false)):
			continue
		var rr: float = radius + 26.0
		if _rpos(r).distance_squared_to(center) <= rr * rr:
			if _try_hit_rival(r, damage, source_slot, _rpos(r) - center):
				any = true
	return any


func hit_rivals_cone(origin: Vector2, dir: Vector2, radius: float, half_angle: float, damage: float, source_slot: String) -> bool:
	var any: bool = false
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	for r in rivals:
		if bool(r.get("dead", false)):
			continue
		var to_r: Vector2 = _rpos(r) - origin
		var dist: float = to_r.length() - 26.0
		if dist > radius:
			continue
		if dist > 32.0 and absf(d.angle_to(to_r)) > half_angle:
			continue
		if _try_hit_rival(r, damage, source_slot, to_r):
			any = true
	return any


func hit_rivals_segment(a: Vector2, b: Vector2, width: float, damage: float, source_slot: String) -> bool:
	var any: bool = false
	var ab: Vector2 = b - a
	var len_sq: float = maxf(ab.length_squared(), 0.001)
	for r in rivals:
		if bool(r.get("dead", false)):
			continue
		var rp: Vector2 = _rpos(r)
		var t: float = clampf((rp - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		if rp.distance_to(closest) <= width + 26.0:
			if _try_hit_rival(r, damage, source_slot, rp - closest):
				any = true
	return any


func _try_hit_rival(r: Dictionary, damage: float, source_slot: String, push_dir: Vector2) -> bool:
	if game == null or game.player == null:
		return false
	var rpos: Vector2 = _rpos(r)
	if not player_pvp_active or not (bool(r.get("pvp_active", false)) or bool(r.get("ambush", false))):
		if _pvp_hint_cd <= 0.0:
			_pvp_hint_cd = 2.2
			if game.hud != null:
				game.hud.toast("Включите PvP-пилюлю — и соперник ответит тем же")
		return false
	if not can_pvp_at(rpos) or not can_pvp_at(game.player.global_position):
		if _pvp_hint_cd <= 0.0:
			_pvp_hint_cd = 2.2
			if game.hud != null:
				game.hud.toast("Мирная зона: PvP-урон запрещён")
		return false
	var final_dmg: float = damage * (1.0 + pvp_bonus())
	r["hp"] = maxf(0.0, float(r.get("hp", 100.0)) - final_dmg)
	r["flash"] = 1.0
	r["prev_pos"] = rpos
	r["pos"] = rpos + (push_dir.normalized() * 8.0 if push_dir.length() > 0.1 else Vector2.ZERO)
	combat_time_left = PVP_COMBAT_LINGER
	if game.fx != null:
		var fcol: Color = Color("#FFE680") if source_slot == "fight" else Color("#7CE8FF")
		game.fx.spawn_burst(rpos + Vector2(0.0, -28.0), fcol, 6, 170.0)
		game.fx.spawn_damage(rpos + Vector2(0.0, -64.0), final_dmg, Color("#FFE680"), false, source_slot != "fight")
	if online and _has_peers():
		rpc_hit_fx.rpc(rpos, Color("#FFE680"), 74.0, final_dmg)
	if float(r.get("hp", 0.0)) <= 0.0:
		_defeat_rival(r)
	return true


func _defeat_rival(r: Dictionary) -> void:
	r["dead"] = true
	r["respawn"] = 5.0
	r["pvp_active"] = false
	r["pvp_countdown"] = 0.0
	r["ambush"] = false
	r["ambush_cd"] = 6.0
	r["fruit_id"] = ""
	r["enemy"] = null
	if game == null or game.player == null:
		return
	var gain: int = 55 + int(r.get("level", 2)) * 8
	var is_pirate: bool = game.player.faction == "Пират"
	if is_pirate:
		bounty += gain
	else:
		honor += gain
	var coins_gain: int = 24 + int(r.get("level", 2)) * 4
	game.player.add_coins(coins_gain)
	duel_wins = mini(duel_total, duel_wins + 1)
	if duel_wins >= duel_total:
		var bonus_gain: int = gain * 2
		if is_pirate:
			bounty += bonus_gain
			honor += bonus_gain / 3
		else:
			honor += bonus_gain
			bounty += bonus_gain / 3
		game.player.add_coins(80)
		if game.hud != null:
			game.hud.toast("Победы %d/%d! %s +%d · монеты +80" % [duel_total, duel_total, "Баунти" if is_pirate else "Честь", bonus_gain])
		duel_wins = 0
		combat_time_left = 0.0
	elif game.hud != null:
		game.hud.toast("Победа %d/%d · %s +%d · монеты +%d" % [duel_wins, duel_total, "Баунти" if is_pirate else "Честь", gain, coins_gain])
	if game.fx != null:
		game.fx.spawn_ring(_rpos(r), Color("#FFE680"), 140.0, 0.5)
		game.fx.spawn_burst(_rpos(r), Color("#FFD36E"), 22, 250.0)
	game.request_save()


func hit_remote_players_cone(origin: Vector2, dir: Vector2, radius: float, half_angle: float, damage: float) -> void:
	if not online or not player_pvp_active:
		return
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	for key in remote_players.keys():
		var rp: Dictionary = remote_players[key] as Dictionary
		if not bool(rp.get("pvp", false)):
			continue
		var rpos: Vector2 = rp.get("pos", Vector2.ZERO) as Vector2
		if not can_pvp_at(rpos):
			continue
		var to_r: Vector2 = rpos - origin
		if to_r.length() - 26.0 > radius:
			continue
		if to_r.length() > 32.0 and absf(d.angle_to(to_r)) > half_angle:
			continue
		var final_dmg: float = damage * (1.0 + pvp_bonus())
		combat_time_left = PVP_COMBAT_LINGER
		rpc_request_damage.rpc_id(int(key), final_dmg, origin)
		if game.fx != null:
			game.fx.spawn_burst(rpos + Vector2(0.0, -28.0), Color("#FFE680"), 8, 190.0)
			game.fx.spawn_damage(rpos + Vector2(0.0, -60.0), final_dmg, Color("#FFE680"), false, true)


# ---------------------------------------------------------------------------
# Чат, рейтинг, облачка
# ---------------------------------------------------------------------------

func quick_phrases() -> Array[String]:
	return ["Привет!", "Го в PvP?", "Хороший бой!", "Помогите!", "Красивое море"]


func add_chat(sender: String, text: String, channel: String = "general") -> void:
	var clean: String = text.strip_edges()
	if clean == "":
		return
	chat_lines.append({"sender": sender, "text": clean, "channel": channel, "t": 0.0, "born": time})
	if chat_lines.size() > 30:
		chat_lines.pop_front()
	if game != null and game.hud != null:
		game.hud.queue_redraw()


func send_chat(text: String) -> void:
	var clean: String = text.strip_edges()
	if clean == "":
		return
	var sender: String = "Игрок"
	if game != null and game.accounts != null and game.accounts.is_logged_in():
		sender = game.accounts.active_nick()
	add_chat(sender, clean)
	say(clean)
	if online and _has_peers():
		rpc_chat.rpc(sender, clean)


func say(text: String) -> void:
	player_speech = text.strip_edges()
	player_speech_until = time + SPEECH_TIME
	queue_redraw()


func rating_entries(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pname: String = "Игрок"
	if game != null and game.accounts != null and game.accounts.is_logged_in():
		pname = game.accounts.active_nick()
	var is_pirate: bool = game != null and game.player != null and game.player.faction == "Пират"
	var my_val: int = bounty if kind == "bounty" else honor
	var my_title: String = bounty_rank(bounty) if kind == "bounty" else honor_rank(honor)
	out.append({"name": pname, "value": my_val, "title": my_title, "is_player": true})
	var rival_vals: Array = [86, 54, 132] if kind == "bounty" else [64, 118, 42]
	for i in range(rivals.size()):
		var r: Dictionary = rivals[i]
		var val: int = int(rival_vals[i % rival_vals.size()])
		var title: String = bounty_rank(val) if kind == "bounty" else honor_rank(val)
		out.append({"name": String(r.get("name", "Охотник морей")), "value": val, "title": title, "is_player": false})
	for key in remote_players.keys():
		var rp: Dictionary = remote_players[key] as Dictionary
		out.append({"name": String(rp.get("name", "Игрок")), "value": 0, "title": "Новичок моря" if kind == "bounty" else "Юнга", "is_player": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("value", 0)) > int(b.get("value", 0)))
	return out


func to_save_dict() -> Dictionary:
	return {
		"bounty": bounty,
		"honor": honor,
		"duel_wins": duel_wins
	}


func apply_save_dict(data: Dictionary) -> void:
	bounty = maxi(0, int(data.get("bounty", 0)))
	honor = maxi(0, int(data.get("honor", 0)))
	duel_wins = clampi(int(data.get("duel_wins", 0)), 0, duel_total - 1)
	player_pvp_active = false
	player_pvp_countdown = 0.0
	combat_time_left = 0.0


# ---------------------------------------------------------------------------
# Отрисовка мира: соперники, удалённые игроки, пилюли PvP и облачка
# ---------------------------------------------------------------------------

func _pill_sb(bg: Color) -> StyleBoxFlat:
	_ensure_styles()
	var key: int = bg.to_rgba32()
	var found: StyleBoxFlat = _pill_sbs.get(key, null) as StyleBoxFlat
	if found != null:
		return found
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(0)
	_pill_sbs[key] = sb
	return sb


func _draw_pill(center: Vector2, text: String, bg: Color, fg: Color, fs: int = 12) -> void:
	var fnt: Font = _font if _font != null else ThemeDB.fallback_font
	var tw: float = fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	var r: Rect2 = Rect2(center.x - tw * 0.5 - 12.0, center.y - 11.0, tw + 24.0, 22.0)
	draw_style_box(_pill_sb(bg), r)
	draw_string(fnt, Vector2(r.position.x + 12.0, r.position.y + 15.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, fg)


func _draw_speech(pos: Vector2, text: String) -> void:
	if text == "":
		return
	_ensure_styles()
	var fnt: Font = _font if _font != null else ThemeDB.fallback_font
	var fs: int = 12
	var tw: float = minf(220.0, fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x + 8.0)
	var lines: int = 1
	if fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x > 210.0:
		lines = 2
	var bh: float = 16.0 + float(lines) * 15.0
	var r: Rect2 = Rect2(pos.x - tw * 0.5 - 10.0, pos.y - 52.0 - bh, tw + 20.0, bh)
	draw_style_box(_sb_speech, r)
	draw_string(fnt, Vector2(r.position.x + 10.0, r.position.y + 18.0), text, HORIZONTAL_ALIGNMENT_LEFT, tw, fs, _c_text)


func _draw_rival(r: Dictionary) -> void:
	_ensure_styles()
	if bool(r.get("dead", false)):
		return
	var pos: Vector2 = _rpos_draw(r)
	var dir: Vector2 = r.get("dir", Vector2.RIGHT) as Vector2
	var hid: String = String(r.get("hero_id", "izumi"))
	var anim: float = float(r.get("attack_anim", 0.0))
	var combo: int = int(r.get("combo", 0))
	ChubrikVisuals._ellipse(self, pos + Vector2(0.0, 16.0), 22.0, 8.0, Color(0.0, 0.0, 0.0, 0.35))
	if bool(r.get("pvp_active", false)) or bool(r.get("ambush", false)):
		var aura: Color = Color("#FF6B5E")
		aura.a = 0.26 + 0.08 * sin(time * 5.0)
		draw_arc(pos + Vector2(0.0, -22.0), 42.0, 0.0, TAU, 16, aura, 3.0, false)
	var rival_slot: String = String(r.get("slot", "fight"))
	ChubrikVisuals.draw_chubrik(self, pos + Vector2(0.0, 18.0), 1.05, hid, dir, time + float(r.get("id", 1)), rival_slot, combo, anim, 0.3, float(r.get("flash", 0.0)))
	var fruit_id: String = String(r.get("fruit_id", ""))
	if fruit_id != "":
		FruitVisuals.draw_fruit_icon(self, fruit_id, pos + Vector2(24.0, -46.0), 30.0, time)
	# Звание и имя.
	var fnt: Font = _font if _font != null else ThemeDB.fallback_font
	var label_txt: String = String(r.get("name", "Охотник морей"))
	var nm_w: float = fnt.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
	var nr: Rect2 = Rect2(pos.x - nm_w * 0.5 - 10.0, pos.y - 108.0, nm_w + 20.0, 20.0)
	draw_style_box(_sb_name, nr)
	draw_string(fnt, Vector2(nr.position.x + 10.0, nr.position.y + 14.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, _c_text)
	# Полоска здоровья.
	var hpw: float = 84.0
	var hpr: Rect2 = Rect2(pos.x - hpw * 0.5, pos.y - 84.0, hpw, 6.0)
	draw_style_box(_sb_hp_bg, hpr)
	var hp_ratio: float = clampf(float(r.get("hp", 1.0)) / maxf(1.0, float(r.get("max_hp", 1.0))), 0.0, 1.0)
	if hp_ratio > 0.0:
		draw_style_box(_sb_hp_fill, Rect2(hpr.position.x, hpr.position.y, maxf(4.0, hpw * hp_ratio), 6.0))
	# PvP-пилюля / отсчёт.
	if bool(r.get("pvp_active", false)):
		_draw_pill(pos + Vector2(0.0, -128.0), "PvP", _c_pvp_bg, _c_text, 11)
	elif float(r.get("pvp_countdown", 0.0)) > 0.0:
		_draw_pill(pos + Vector2(0.0, -128.0), "PvP через %d..." % int(ceil(float(r.get("pvp_countdown", 0.0)))), _c_pill_dark, _c_text, 11)
	elif bool(r.get("ambush", false)):
		_draw_pill(pos + Vector2(0.0, -128.0), "Вызов на бой", _c_pvp_bg, _c_text, 11)
	# Облачко.
	var rid: int = int(r.get("id", 0))
	if rival_speech.has(rid):
		var sp: Dictionary = rival_speech[rid] as Dictionary
		if time < float(sp.get("until", 0.0)):
			_draw_speech(pos, String(sp.get("text", "")))
		else:
			rival_speech.erase(rid)


func _draw_remote_player(key: int, rp: Dictionary) -> void:
	_ensure_styles()
	var pos: Vector2 = rp.get("pos", Vector2.ZERO) as Vector2
	var hid: String = String(rp.get("hero_id", "izumi"))
	var slot: String = String(rp.get("slot", "fight"))
	var dir: Vector2 = rp.get("facing", Vector2.RIGHT) as Vector2
	var combo: int = int(rp.get("combo", 0))
	ChubrikVisuals._ellipse(self, pos + Vector2(0.0, 16.0), 22.0, 8.0, Color(0.0, 0.0, 0.0, 0.35))
	if bool(rp.get("pvp", false)):
		var aura: Color = Color("#FF6B5E")
		aura.a = 0.26 + 0.08 * sin(time * 5.0)
		draw_arc(pos + Vector2(0.0, -22.0), 42.0, 0.0, TAU, 16, aura, 3.0, false)
	ChubrikVisuals.draw_chubrik(self, pos + Vector2(0.0, 18.0), 1.05, hid, dir, time + float(key) * 0.7, slot, combo, 0.0, 0.3, 0.0)
	var fnt: Font = _font if _font != null else ThemeDB.fallback_font
	var label_txt: String = String(rp.get("name", "Игрок"))
	var nm_w: float = fnt.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
	var nr: Rect2 = Rect2(pos.x - nm_w * 0.5 - 10.0, pos.y - 108.0, nm_w + 20.0, 20.0)
	draw_style_box(_sb_name, nr)
	draw_string(fnt, Vector2(nr.position.x + 10.0, nr.position.y + 14.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, _c_text)
	if bool(rp.get("pvp", false)):
		_draw_pill(pos + Vector2(0.0, -128.0), "PvP", _c_pvp_bg, _c_text, 11)
	if time < float(rp.get("speech_until", 0.0)):
		_draw_speech(pos, String(rp.get("speech", "")))


func _draw() -> void:
	if game == null or game.player == null:
		return
	if not game.game_started:
		return
	if not online:
		for r in rivals:
			if bool(r.get("sleep", false)):
				continue
			_draw_rival(r)
	for key in remote_players:
		_draw_remote_player(int(key), remote_players[key] as Dictionary)
	var p: Player = game.player
	if not game.game_started:
		return
	var ppos: Vector2 = p.global_position
	if player_pvp_active:
		_draw_pill(ppos + Vector2(0.0, -126.0), "PvP", _c_pvp_bg, _c_text, 12)
		_draw_pill(ppos + Vector2(0.0, -150.0), "%s · %d/%d" % [player_rank_title(), duel_wins, duel_total], _c_card, Color("#9AA3B2"), 10)
	elif player_pvp_countdown > 0.0:
		_draw_pill(ppos + Vector2(0.0, -126.0), "PvP через %d..." % int(ceil(player_pvp_countdown)), _c_pill_dark, _c_text, 12)
	if player_speech != "" and time <= player_speech_until:
		_draw_speech(ppos, player_speech)
	if in_combat():
		var who: String = "Баунти" if p.faction == "Пират" else "Честь"
		_draw_pill(ppos + Vector2(0.0, 39.0), "В бою — %s под угрозой · %.1f с" % [who, combat_time_left], _c_combat_bg, _c_text, 11)
