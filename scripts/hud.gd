class_name GameHud
extends Control

## Полностью процедурный HUD Sable Fruits: статус, компас, джойстик, боевые кнопки,
## тосты и все модальные окна (выбор героини, персонаж, плоды, техники, лодки,
## учитель, крутильщик плодов, портал, оружейник, магазин плодов, квесты).

const MOUSE_POINTER := 1000
const HUD_STATE_CHECK_INTERVAL := 0.125
const FPS_UPDATE_INTERVAL := 0.5
const SKILL_KEYS := ["Z", "X", "C", "V", "F"]
const FRUIT_PAGE_SIZE := 6
const INV_PAGE_SIZE := 6
const CELL_W := 118.0
const STRIP_W := 1416.0
const STRIP_RARITIES := ["common", "uncommon", "common", "rare", "uncommon", "common", "legendary", "uncommon", "rare", "common", "uncommon", "common"]

var game: SkySeaMain = null

# --- Состояние модальных окон ---
var modal_kind: String = ""
var modal_island: String = ""
var modal_npc: String = ""
var fruit_page: int = 0
var _state_check_timer: float = 0.0
var _tick_accum: float = 0.0
var _force_state_check: bool = true
var _fps_timer: float = 0.0
var _fps_text: String = ""
# Кэш параметров для dirty-проверки HUD без форматирования строк в _process().
var _c_modal_kind: String = "~"
var _c_modal_island: String = "~"
var _c_modal_npc: String = "~"
var _c_fruit_page: int = -1
var _c_spin_state: String = "~"
var _c_spin_id: String = "~"
var _c_joy_active: bool = false
var _c_held_menu: bool = false
var _c_hotbar_more: bool = false
var _c_active_slot_ptr: int = -1
var _c_inv_tab: String = "~"
var _c_inv_filter: String = "~"
var _c_inv_filter_open: bool = false
var _c_inv_page: int = -1
var _c_inv_search: String = "~"
var _c_inv_search_focus: bool = false
var _c_inv_sel: String = "~"
var _c_inv_panel_q: int = -1
var _c_game_started: bool = false
var _c_hint: String = "~"
var _c_compass_id: String = "~"
var _c_quest_id: String = "~"
var _c_quest_island: String = "~"
var _c_quest_prog: int = -1
var _c_quest_target: int = -1
var _c_completed: Array = []
var _c_dialogue_open: bool = false
var _c_dialogue_role: String = "~"
var _c_dialogue_name: String = "~"
var _c_dialogue_line: String = "~"
var _c_has_player: bool = false
var _c_level: int = -1
var _c_hp_q: int = -1
var _c_max_hp_q: int = -1
var _c_coins: int = -1
var _c_xp: int = -1
var _c_xp_next: int = -1
var _c_faction: String = "~"
var _c_hero: String = "~"
var _c_stat_points: int = -1
var _c_stats: Dictionary = {}
var _c_cur_fruit: String = "~"
var _c_eaten_fruit: String = "~"
var _c_held_fruit: String = "~"
var _c_active_slot: int = -1
var _c_equipped_sword: String = "~"
var _c_owned_swords: Array = []
var _c_sword_mastery_q: int = -1
var _c_sword_cd_q: int = -1
var _c_fruit_mastery: Dictionary = {}
var _c_fruit_inv: Array = []
var _c_owned_boats: Array = []
var _c_active_boat: String = "~"
var _c_techniques: Dictionary = {}
var _c_aura: bool = false
var _c_instinct: bool = false
var _c_fury_q: int = -1
var _c_energy_q: int = -1
var _c_dragon_form: int = -1
var _c_attack_held: bool = false
var _c_fury_anim_q: int = -1
var _c_weapon_level: int = -1
var _c_active_quest: String = "~"
var _c_in_boat: bool = false
var _c_skill_cd_q: int = -1
var _cd_pts: PackedVector2Array = PackedVector2Array()
var _c_near_island: String = "~"
var _c_px: int = -999999
var _c_py: int = -999999
var _c_compass_isl: String = "~"
var _c_compass_dist_q: int = -999999
var _c_compass_dx: int = -999999
var _c_compass_dy: int = -999999
var _c_dead: bool = false
var _c_auth_mode: String = "~"
var _c_auth_focus: String = "~"
var _c_auth_show_pass: bool = false
var _c_auth_error: String = "~"
var _c_loading_q: int = -1
var _c_chat_open: bool = false
var _c_chat_tab: String = "~"
var _c_chat_input: String = "~"
var _c_chat_focus: bool = false
var _c_online_focus: String = "~"
var _c_online_msg: String = "~"
var _c_online_empty: bool = false
var _c_net_pvp: bool = false
var _c_net_pvp_cd: int = -1
var _c_net_combat: int = -1
var _c_net_bounty: int = -1
var _c_net_honor: int = -1
var _c_duel_wins: int = -1
var _c_net_online: bool = false
var _c_net_room: String = "~"
var _c_net_chat_n: int = -1
var _c_net_rivals_n: int = -1
var _c_net_time_q: int = -1
# Кэш StyleBoxFlat и буфер эллипса: без новых аллокаций в _draw().
var _sb_cache: Dictionary = {}
var _ellipse_pts: PackedVector2Array = PackedVector2Array()

# --- Гача-барабан ---
var spin_state: String = "idle"
var spin_t: float = 0.0
var spin_speed: float = 0.0
var spin_result: Dictionary = {}
var drum_offset: float = 0.0
var land_from: float = 0.0
var land_to: float = 0.0
var land_t: float = 1.0

# --- Ввод ---
var pointers: Dictionary = {}
var joy_pointer: int = -1
var joy_vector: Vector2 = Vector2.ZERO
var joy_knob: Vector2 = Vector2.ZERO
var held_menu_open: bool = false
var hotbar_more_open: bool = false
var hotbar_more_t: float = 0.0
var _hotbar_more_animating: bool = false
var _hotbar_sb_idle: StyleBoxFlat = null
var _hotbar_sb_active: StyleBoxFlat = null

# --- Визуальные таймеры ---
var press_timers: Dictionary = {}
var toasts: Array[Dictionary] = []
var hot_regions: Array[Dictionary] = []
var _logo_tex: Texture2D = null
var _logo_checked: bool = false
var _hero_tex_cache: Dictionary = {}
# --- Экран загрузки: предвыделенные буферы и кэшированные капсулы прогресса ---
var _loading_wave_pts: PackedVector2Array = PackedVector2Array()
var _loading_quad_pts: PackedVector2Array = PackedVector2Array()
var _loading_cap_sb: StyleBoxFlat = null
var _loading_fill_sb: StyleBoxFlat = null
# --- Кэш хотбара: packed-массивы без Array[Dictionary] в _draw() ---
var _hotbar_kind: PackedStringArray = PackedStringArray()
var _hotbar_id: PackedStringArray = PackedStringArray()
var _hotbar_count: int = 0
# Инвентарь «Вещи»: вкладки, поиск, фильтр и выдвижная панель деталей.
var inv_tab: String = "backpack"
var inv_filter: String = "all"
var inv_filter_open: bool = false
var inv_page: int = 0
var inv_search: String = ""
var inv_search_focus: bool = false
var inv_sel: String = ""
var inv_panel_t: float = 0.0
var _inv_animating: bool = false
var _inv_anim_t: float = 0.0
var _inv_tween: Tween = null
var _inv_last_item: Dictionary = {}

# --- Аккаунты, главное меню, загрузка ---
var auth_mode: String = "register"
var auth_nick: String = ""
var auth_user: String = ""
var auth_pass: String = ""
var auth_show_pass: bool = false
var auth_focus: String = ""
var auth_error: String = ""
var loading_t: float = 0.0
var loading_done: bool = false
var _menu_anim: Dictionary = {}
var _slot_tex_cache: Dictionary = {}
var _overlay: HudOverlay = null

# --- Чат и онлайн ---
var chat_open: bool = false
var chat_tab: String = "general"
var chat_input: String = ""
var chat_focus: bool = false
var online_addr: String = "127.0.0.1:29100"
var online_code: String = ""
var online_focus: String = ""
var online_msg: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_wave_pts.resize(41)
	_loading_quad_pts.resize(4)
	_hotbar_style(false)
	_overlay = HudOverlay.new()
	_overlay.name = "Overlay"
	_overlay.hud = self
	_overlay.z_index = -1
	add_child(_overlay)
	set_process(true)
	queue_redraw()


func bind_game(main_ref: SkySeaMain) -> void:
	game = main_ref
	fruit_page = 0
	_force_state_check = true
	queue_redraw()


# ---------------------------------------------------------------------------
# Публичный API для main / player
# ---------------------------------------------------------------------------

func open_modal(kind: String, island_id: String = "", npc_name: String = "") -> void:
	if kind == "":
		close_modal()
		return
	if game != null and game.dialogue_open:
		game.end_dialogue()
	if inv_search_focus:
		inv_search_focus = false
		DisplayServer.virtual_keyboard_hide()
	held_menu_open = false
	hotbar_more_open = false
	hotbar_more_t = 0.0
	_hotbar_more_animating = false
	if chat_focus:
		_set_chat_focus(false)
	if online_focus != "":
		_set_online_focus("")
	if auth_focus != "":
		auth_focus = ""
		DisplayServer.virtual_keyboard_hide()
	modal_kind = kind
	modal_island = island_id
	modal_npc = npc_name
	if kind == "loading":
		loading_t = 0.0
		loading_done = false
	if kind == "auth":
		auth_error = ""
		auth_focus = ""
		DisplayServer.virtual_keyboard_hide()
	if kind == "menu":
		_menu_anim.clear()
	if kind == "inventory":
		inv_tab = "backpack"
		inv_filter = "all"
		inv_filter_open = false
		inv_page = 0
		inv_search = ""
		inv_search_focus = false
		inv_sel = ""
		inv_panel_t = 0.0
		_inv_animating = false
		if _inv_tween != null and _inv_tween.is_valid():
			_inv_tween.kill()
	fruit_page = 0
	spin_state = "idle"
	spin_t = 0.0
	spin_result = {}
	land_t = 1.0
	_reset_pointers()
	if game != null:
		game.clear_aim_preview()
	queue_redraw()


func open_npc_modal(role: String, island_id: String, npc_name: String) -> void:
	match role:
		"boat":
			open_modal("boat_shop", island_id, npc_name)
		"fruit_spinner":
			open_modal("spinner", island_id, npc_name)
		"sword_dealer":
			open_modal("sword_dealer", island_id, npc_name)
		"technique_teacher":
			open_modal("teacher", island_id, npc_name)
		"weapon_merchant":
			open_modal("weapon", island_id, npc_name)
		"fruit_merchant":
			open_modal("fruit_shop", island_id, npc_name)
		_:
			open_modal("quest", island_id, npc_name)


func close_modal() -> void:
	held_menu_open = false
	hotbar_more_open = false
	hotbar_more_t = 0.0
	_hotbar_more_animating = false
	if inv_search_focus:
		inv_search_focus = false
		DisplayServer.virtual_keyboard_hide()
	if _inv_tween != null and _inv_tween.is_valid():
		_inv_tween.kill()
	inv_sel = ""
	inv_panel_t = 0.0
	_inv_animating = false
	inv_filter_open = false
	if chat_focus:
		chat_focus = false
		DisplayServer.virtual_keyboard_hide()
	if online_focus != "":
		online_focus = ""
		DisplayServer.virtual_keyboard_hide()
	auth_focus = ""
	modal_kind = ""
	modal_island = ""
	modal_npc = ""
	spin_state = "idle"
	spin_t = 0.0
	spin_result = {}
	land_t = 1.0
	_reset_pointers()
	if game != null:
		game.clear_aim_preview()
	queue_redraw()


func on_dialogue_opened() -> void:
	held_menu_open = false
	hotbar_more_open = false
	hotbar_more_t = 0.0
	_hotbar_more_animating = false
	_reset_pointers()
	if game != null:
		game.clear_aim_preview()
	queue_redraw()


func on_dialogue_closed() -> void:
	if game != null:
		game.clear_aim_preview()
	queue_redraw()


## Точка касания принадлежит HUD (кнопки, джойстик, хотбар, карточка диалога, модалка).
func is_touch_ui_point(pos: Vector2) -> bool:
	if modal_kind != "":
		return true
	if not _hit_region(pos).is_empty():
		return true
	if _joy_zone().has_point(pos):
		return true
	if _hotbar_bounds().has_point(pos):
		return true
	if game != null and game.dialogue_open and _dialogue_card_rect().has_point(pos):
		return true
	return false


func is_modal_open() -> bool:
	return modal_kind != ""


## Короткая вспышка на весь экран (финал C East) — рисуется лёгким слоем Overlay.
func screen_flash(color: Color = Color(1.0, 1.0, 1.0, 1.0), duration: float = 0.3) -> void:
	if _overlay != null:
		_overlay.start_flash(color, duration)


func toast(text: String) -> void:
	if text == "":
		return
	toasts.append({"text": text, "t": 0.0, "life": 2.8})
	if toasts.size() > 4:
		toasts.pop_front()
	queue_redraw()


func get_move_vector() -> Vector2:
	if modal_kind != "" or game == null or not game.game_started:
		return Vector2.ZERO
	return joy_vector


# ---------------------------------------------------------------------------
# Ввод: мультитач (ScreenTouch/ScreenDrag) + мышь для отладки
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if game == null:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if modal_kind == "auth" and auth_focus != "":
				if ke.keycode == KEY_BACKSPACE or ke.keycode == KEY_DELETE:
					_auth_backspace()
				elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
					_submit_auth()
				elif ke.keycode == KEY_ESCAPE:
					_set_auth_focus("")
				elif ke.keycode == KEY_TAB:
					_auth_cycle_focus()
				elif ke.unicode >= 32:
					_auth_type_char(String.chr(ke.unicode))
				return
			if chat_focus:
				if ke.keycode == KEY_BACKSPACE or ke.keycode == KEY_DELETE:
					if chat_input.length() > 0:
						chat_input = chat_input.substr(0, chat_input.length() - 1)
						queue_redraw()
				elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
					if game.net != null and chat_input.strip_edges() != "":
						game.net.send_chat(chat_input)
						chat_input = ""
					_set_chat_focus(false)
				elif ke.keycode == KEY_ESCAPE:
					_set_chat_focus(false)
				elif ke.unicode >= 32 and chat_input.length() < 80:
					chat_input += String.chr(ke.unicode)
					queue_redraw()
				return
			if online_focus != "":
				if ke.keycode == KEY_BACKSPACE or ke.keycode == KEY_DELETE:
					if online_focus == "addr":
						if online_addr.length() > 0:
							online_addr = online_addr.substr(0, online_addr.length() - 1)
					elif online_code.length() > 0:
						online_code = online_code.substr(0, online_code.length() - 1)
					queue_redraw()
				elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_ESCAPE:
					_set_online_focus("")
				elif ke.unicode >= 32:
					var ch: String = String.chr(ke.unicode)
					if online_focus == "addr":
						if online_addr.length() < 26 and (ch == "." or ch == ":" or ch == "-" or (ch >= "0" and ch <= "9") or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z")):
							online_addr += ch
					elif online_code.length() < 6 and ch >= "0" and ch <= "9":
						online_code += ch
					queue_redraw()
				return
			if modal_kind == "inventory" and inv_search_focus:
				if ke.keycode == KEY_BACKSPACE or ke.keycode == KEY_DELETE:
					if inv_search.length() > 0:
						inv_search = inv_search.substr(0, inv_search.length() - 1)
						inv_page = 0
						_inv_deselect(false)
						queue_redraw()
				elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
					_set_inv_search_focus(false)
				elif ke.keycode == KEY_ESCAPE:
					_set_inv_search_focus(false)
				elif ke.unicode >= 32 and inv_search.length() < 28:
					inv_search += String.chr(ke.unicode)
					inv_page = 0
					_inv_deselect(false)
					queue_redraw()
		return
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			_pointer_down(te.index, te.position)
		else:
			_pointer_up(te.index)
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		_pointer_move(de.index, de.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pointer_down(MOUSE_POINTER, mb.position)
			else:
				_pointer_up(MOUSE_POINTER)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if pointers.has(MOUSE_POINTER):
			_pointer_move(MOUSE_POINTER, mm.position)


func _set_inv_search_focus(on: bool) -> void:
	inv_search_focus = on
	if on:
		# type=0 (KEYBOARD_TYPE_DEFAULT): индекс в enum Android-клавиатуры Godot, любое другое значение роняет приложение.
		DisplayServer.virtual_keyboard_show(inv_search, Rect2(), 0, 28, inv_search.length())
	else:
		DisplayServer.virtual_keyboard_hide()
	queue_redraw()


func _auth_field_text(field: String) -> String:
	if field == "nick":
		return auth_nick
	if field == "user":
		return auth_user
	if field == "pass":
		return auth_pass
	return ""


func _set_auth_focus(field: String) -> void:
	auth_focus = field
	auth_error = ""
	if field == "":
		DisplayServer.virtual_keyboard_hide()
	else:
		var t: String = _auth_field_text(field)
		# Тип клавиатуры — валидный индекс VirtualKeyboardType (0 default, 6 password).
		var kb_type: int = 6 if field == "pass" else 0
		var kb_max: int = 18 if field == "nick" else (16 if field == "user" else 32)
		DisplayServer.virtual_keyboard_show(t, Rect2(), kb_type, kb_max, t.length())
	queue_redraw()


func _auth_cycle_focus() -> void:
	if auth_mode == "register":
		if auth_focus == "nick":
			_set_auth_focus("user")
		elif auth_focus == "user":
			_set_auth_focus("pass")
		else:
			_set_auth_focus("nick")
	else:
		_set_auth_focus("pass" if auth_focus == "user" else "user")


func _auth_backspace() -> void:
	if auth_focus == "nick":
		if auth_nick.length() > 0:
			auth_nick = auth_nick.substr(0, auth_nick.length() - 1)
	elif auth_focus == "user":
		if auth_user.length() > 0:
			auth_user = auth_user.substr(0, auth_user.length() - 1)
	elif auth_focus == "pass":
		if auth_pass.length() > 0:
			auth_pass = auth_pass.substr(0, auth_pass.length() - 1)
	_refresh_auth_kb()
	queue_redraw()


func _auth_type_char(ch: String) -> void:
	if ch == "" or ch.unicode_at(0) < 32:
		return
	if auth_focus == "nick":
		if auth_nick.length() < 18:
			auth_nick += ch
	elif auth_focus == "user":
		var low: String = ch.to_lower()
		if low == "_" or (low >= "a" and low <= "z") or (low >= "0" and low <= "9"):
			if auth_user.length() < 16:
				auth_user += low
	elif auth_focus == "pass":
		if auth_pass.length() < 32:
			auth_pass += ch
	_refresh_auth_kb()
	queue_redraw()


func _refresh_auth_kb() -> void:
	# Повторный вызов virtual_keyboard_show на каждый символ сбрасывал IME и мог ронять ввод,
	# поэтому клавиатура открывается один раз при фокусе и остаётся открытой.
	pass


func _submit_auth() -> void:
	if game == null or game.accounts == null:
		return
	var err: String = ""
	if auth_mode == "register":
		err = game.accounts.register(auth_nick, auth_user, auth_pass)
	else:
		err = game.accounts.login(auth_user, auth_pass)
	if err != "":
		auth_error = err
		queue_redraw()
		return
	auth_error = ""
	auth_focus = ""
	auth_nick = ""
	auth_user = ""
	auth_pass = ""
	auth_show_pass = false
	DisplayServer.virtual_keyboard_hide()
	game.on_account_authenticated()


func _set_chat_focus(on: bool) -> void:
	chat_focus = on
	if on:
		chat_open = true
		DisplayServer.virtual_keyboard_show(chat_input, Rect2(), 0, 80, chat_input.length())
	else:
		DisplayServer.virtual_keyboard_hide()
	queue_redraw()


func _set_online_focus(field: String) -> void:
	online_focus = field
	if field == "":
		DisplayServer.virtual_keyboard_hide()
	else:
		var t: String = online_addr if field == "addr" else online_code
		var kb_type: int = 0 if field == "addr" else 2
		var kb_max: int = 26 if field == "addr" else 6
		DisplayServer.virtual_keyboard_show(t, Rect2(), kb_type, kb_max, t.length())
	queue_redraw()


func _online_host() -> String:
	if game == null or game.net == null:
		return "Сеть недоступна"
	var err: String = game.net.host_game(NetManager.NET_PORT_DEFAULT)
	if err != "":
		return err
	return "Комната создана · код %s · порт %d" % [game.net.room_code, game.net.port]


func _online_join() -> String:
	if game == null or game.net == null:
		return "Сеть недоступна"
	var code: String = online_code.strip_edges()
	var src: String = code if code != "" else online_addr.strip_edges()
	if src == "":
		return "Введите IP:порт или код комнаты"
	var err: String = game.net.join_game(src)
	if err != "":
		return err
	return "Подключение к %s..." % src


func _energy_ratio(p: Player) -> float:
	if p == null:
		return 0.0
	if p.current_fruit == Player.DRAGON_ID:
		return clampf(p.energy / maxf(1.0, p.max_energy), 0.0, 1.0)
	var count: int = p.get_active_skill_count()
	if count <= 0:
		return 0.0
	var ak: String = p.active_kind()
	var total: float = 0.0
	for i in range(count):
		var cd: float = 0.0
		var mx: float = 1.0
		if ak == "sword" and i < p.sword_skill_cd.size():
			cd = float(p.sword_skill_cd[i])
			mx = maxf(0.01, float(p.sword_skill_max_cd[i]) if i < p.sword_skill_max_cd.size() else 1.0)
		elif ak == "fruit_eaten" and i < p.skill_cd.size():
			cd = float(p.skill_cd[i])
			mx = maxf(0.01, float(p.skill_max_cd[i]) if i < p.skill_max_cd.size() else 1.0)
		total += 1.0 - clampf(cd / mx, 0.0, 1.0)
	return clampf(total / float(count), 0.0, 1.0)


func _skill_slot_center(slot: int) -> Vector2:
	var sw: float = size.x
	var sh: float = size.y
	match slot:
		0:
			return Vector2(sw - 448.0, sh - 280.0)
		1:
			return Vector2(sw - 420.0, sh - 196.0)
		2:
			return Vector2(sw - 382.0, sh - 118.0)
		3:
			return Vector2(sw - 520.0, sh - 214.0)
		_:
			return Vector2(sw - 494.0, sh - 132.0)


func _active_skill_pointer_slot() -> int:
	for key in pointers:
		var pd: Dictionary = pointers[key] as Dictionary
		var sl: int = int(pd.get("skill", -1))
		if sl >= 0:
			return sl
	return -1


func _refresh_hotbar_cache(p: Player) -> void:
	# Слоты только из реально полученных вещей (единый источник — Player):
	# 0) Борьба, далее экипированный меч, съеденный плод, плод в руке, остальные мечи.
	if p == null:
		_hotbar_count = 0
		_hotbar_kind.resize(0)
		_hotbar_id.resize(0)
		return
	var n: int = p.slot_count()
	var dirty: bool = n != _hotbar_count or _hotbar_kind.size() != n
	if not dirty:
		for i in range(n):
			if _hotbar_kind[i] != p.slot_kind_at(i) or _hotbar_id[i] != p.slot_id_at(i):
				dirty = true
				break
	if not dirty:
		return
	_hotbar_count = n
	_hotbar_kind.resize(n)
	_hotbar_id.resize(n)
	for i in range(n):
		_hotbar_kind[i] = p.slot_kind_at(i)
		_hotbar_id[i] = p.slot_id_at(i)


func _hotbar_bounds() -> Rect2:
	var sw: float = size.x
	var sh: float = size.y
	var cell: float = 52.0
	var gap: float = 6.0
	var n: int = 4
	if game != null and game.player != null:
		_refresh_hotbar_cache(game.player)
		if _hotbar_count <= 3:
			n = maxi(1, _hotbar_count)
	var total_w: float = float(n) * cell + float(n - 1) * gap
	var x0: float = (sw - total_w) * 0.5
	var y: float = sh - 60.0
	var top: float = y
	if hotbar_more_t > 0.005:
		top -= cell + gap
	return Rect2(x0 - 8.0, top - 6.0, total_w + 16.0, (y + cell) - top + 12.0)


func _dialogue_card_rect() -> Rect2:
	var sw: float = size.x
	var sh: float = size.y
	var right: float = sw - 24.0
	var left: float = maxf(280.0, sw * 0.24)
	if left > right - 220.0:
		left = maxf(12.0, right - 220.0)
	var opts_n: int = 1
	if game != null and game.dialogue_open:
		opts_n = game.dialogue_options().size() + 1
	var rows: int = int(ceil(float(maxi(1, opts_n)) / 3.0))
	var h: float = 128.0 + float(rows) * 44.0 + 14.0
	return Rect2(left, sh - h - 12.0, maxf(220.0, right - left), h)


func _held_menu_rect() -> Rect2:
	var sw: float = size.x
	var sh: float = size.y
	var w: float = 282.0
	var h: float = 124.0
	var bar: Rect2 = _hotbar_bounds()
	return Rect2((sw - w) * 0.5, bar.position.y - h - 10.0, w, h)


func _pointer_down(index: int, pos: Vector2) -> void:
	if pointers.has(index):
		return
	if modal_kind != "":
		var hit_modal: Dictionary = _hit_region(pos)
		if not hit_modal.is_empty():
			pointers[index] = {"pos": pos, "joy": false, "skill": -1}
			_trigger(hit_modal)
		return
	if game == null or not game.game_started:
		return
	var hit: Dictionary = _hit_region(pos)
	if held_menu_open:
		var hid_cur: String = String(hit.get("id", "")) if not hit.is_empty() else ""
		var hit_meta_cur: Dictionary = (hit.get("meta", {}) as Dictionary) if not hit.is_empty() else {}
		var hit_held_slot: bool = String(hit_meta_cur.get("kind", "")) == "fruit_held"
		if not hid_cur.begins_with("held_") and not hit_held_slot:
			held_menu_open = false
			queue_redraw()
	if not hit.is_empty():
		var hid: String = String(hit.get("id", ""))
		if hid.begins_with("skill_"):
			var slot_s: int = int(hid.trim_prefix("skill_"))
			pointers[index] = {"pos": pos, "joy": false, "skill": slot_s, "start": pos, "start_ms": Time.get_ticks_msec(), "aiming": true, "hold_fired": false}
			press_timers[hid] = 0.16
			game.aim_preview_slot(slot_s, _skill_slot_center(slot_s), pos, false)
			_redraw_overlay()
			queue_redraw()
			return
		if hid == "attack" and game.player != null:
			game.player.attack_held = true
		pointers[index] = {"pos": pos, "joy": false, "skill": -1, "action": hid}
		_trigger(hit)
		return
	if _joy_zone().has_point(pos):
		pointers[index] = {"pos": pos, "joy": true, "skill": -1}
		joy_pointer = index
		joy_knob = Vector2.ZERO
		joy_vector = Vector2.ZERO
		_update_joy(pos)
		_redraw_overlay()
		return
	queue_redraw()


func _pointer_move(index: int, pos: Vector2) -> void:
	if not pointers.has(index):
		return
	var p: Dictionary = pointers[index] as Dictionary
	p["pos"] = pos
	pointers[index] = p
	if bool(p.get("joy", false)) and index == joy_pointer:
		_update_joy(pos)
		return
	elif int(p.get("skill", -1)) >= 0 and game != null:
		if bool(p.get("hold_fired", false)):
			return
		var sl: int = int(p["skill"])
		var anchor: Vector2 = _skill_slot_center(sl)
		var canceled: bool = pos.distance_to(anchor) > 115.0
		p["aiming"] = true
		pointers[index] = p
		game.aim_preview_slot(sl, anchor, pos, canceled)
		_redraw_overlay()


func _pointer_up(index: int) -> void:
	if not pointers.has(index):
		return
	var p: Dictionary = pointers[index] as Dictionary
	var was_joy: bool = bool(p.get("joy", false)) and index == joy_pointer
	var was_skill: bool = int(p.get("skill", -1)) >= 0 and game != null
	var was_action: String = String(p.get("action", ""))
	var pl_up: Player = game.player if game != null else null
	if was_joy:
		joy_pointer = -1
		joy_vector = Vector2.ZERO
		joy_knob = Vector2.ZERO
	elif was_skill:
		var sl: int = int(p["skill"])
		var anchor: Vector2 = _skill_slot_center(sl)
		var start_pos: Vector2 = p.get("start", anchor) as Vector2
		var end_pos: Vector2 = p.get("pos", start_pos) as Vector2
		var elapsed: int = Time.get_ticks_msec() - int(p.get("start_ms", 0))
		var moved: float = end_pos.distance_to(start_pos)
		var canceled: bool = end_pos.distance_to(anchor) > 115.0
		var hold_fired: bool = bool(p.get("hold_fired", false))
		if hold_fired:
			game.clear_aim_preview()
		elif canceled:
			game.cast_slot_aimed(sl, anchor, end_pos, true)
		else:
			var hold_release: bool = false
			if sl == 0 and pl_up != null and pl_up.current_fruit == Player.DRAGON_ID:
				hold_release = elapsed >= 260 and moved < 28.0
			if moved < 14.0 or elapsed < 140:
				game.tap_cast_slot(sl, hold_release)
			else:
				game.cast_slot_aimed(sl, anchor, end_pos, false, hold_release)
	if was_action == "attack" and pl_up != null:
		pl_up.attack_held = false
	pointers.erase(index)
	# Полный HUD здесь не перерисовываем: снятие пальца с прыжка/рывка/удара
	# не должно вызывать тяжёлый redraw. Overlay нужен только для джойстика/прицела.
	if was_joy or was_skill:
		_redraw_overlay()


func _reset_pointers() -> void:
	pointers.clear()
	joy_pointer = -1
	joy_vector = Vector2.ZERO
	joy_knob = Vector2.ZERO
	if game != null:
		if game.player != null:
			game.player.attack_held = false
		game.clear_aim_preview()
	_redraw_overlay()


## Перерисовать только лёгкий слой компаса/джойстика/прицела, не весь HUD.
func _redraw_overlay() -> void:
	if _overlay != null:
		_overlay.queue_redraw()


func _update_joy(pos: Vector2) -> void:
	var base: Vector2 = _joy_base()
	var off: Vector2 = pos - base
	var max_r: float = 62.0
	var dl: float = off.length()
	if dl > max_r:
		off = off / dl * max_r
		dl = max_r
	joy_knob = off
	if dl < 8.0:
		joy_vector = Vector2.ZERO
	else:
		joy_vector = off / max_r
	_redraw_overlay()


func _joy_base() -> Vector2:
	return Vector2(146.0, size.y - 142.0)


func _joy_zone() -> Rect2:
	return Rect2(8.0, size.y - 286.0, 300.0, 276.0)


func _hit_region(pos: Vector2) -> Dictionary:
	var i: int = hot_regions.size() - 1
	while i >= 0:
		var reg: Dictionary = hot_regions[i]
		if (reg.get("rect", Rect2()) as Rect2).has_point(pos):
			return reg
		i -= 1
	return {}


func _trigger(reg: Dictionary) -> void:
	var id: String = String(reg.get("id", ""))
	var meta: Dictionary = reg.get("meta", {}) as Dictionary
	# Боевые кнопки (удар/прыжок/рывок/действие) не анимируют нажатие и не
	# перерисовывают весь тяжёлый HUD: отклик даёт мир и лёгкий слой Overlay.
	if id != "attack" and id != "jump" and id != "dash" and id != "interact":
		press_timers[id] = 0.16
		queue_redraw()
	_activate(id, meta)


func _push_region(id: String, rect: Rect2, meta: Dictionary = {}) -> void:
	hot_regions.append({"id": id, "rect": rect, "meta": meta})


# ---------------------------------------------------------------------------
# Действия
# ---------------------------------------------------------------------------

func _activate(id: String, meta: Dictionary) -> void:
	if game == null:
		return
	var p: Player = game.player
	if id == "close_modal":
		if game != null and not game.game_started and game.accounts != null and game.accounts.is_logged_in():
			open_modal("menu")
		else:
			close_modal()
		return
	if id == "open_stats":
		open_modal("stats")
		return
	if id == "open_inventory":
		open_modal("inventory")
		return
	if id == "faction_pirate":
		game.choose_faction("Пират")
		queue_redraw()
		return
	if id == "faction_navy":
		game.choose_faction("Дозорный")
		queue_redraw()
		return
	if id == "auth_tab_register" or id == "auth_tab_login":
		var nm_tab: String = id.trim_prefix("auth_tab_")
		if auth_mode != nm_tab:
			auth_mode = nm_tab
			auth_error = ""
			auth_focus = ""
			DisplayServer.virtual_keyboard_hide()
		queue_redraw()
		return
	if id == "auth_eye":
		auth_show_pass = not auth_show_pass
		queue_redraw()
		return
	if id.begins_with("auth_field_"):
		var fld: String = id.trim_prefix("auth_field_")
		if fld == "nick" and auth_mode != "register":
			return
		_set_auth_focus("" if auth_focus == fld else fld)
		return
	if id == "auth_submit":
		_submit_auth()
		return
	if id == "menu_play":
		_menu_anim[id] = 0.0
		game.menu_play()
		return
	if id == "menu_settings":
		_menu_anim[id] = 0.0
		game.menu_open_settings()
		return
	if id == "menu_telegram":
		_menu_anim[id] = 0.0
		game.menu_telegram()
		return
	if id == "menu_switch":
		_menu_anim[id] = 0.0
		game.menu_switch_account()
		return
	if id == "pvp_toggle" or id == "settings_pvp":
		if game.has_method("toggle_pvp"):
			game.toggle_pvp()
		queue_redraw()
		return
	if id == "chat_toggle":
		chat_open = not chat_open
		if not chat_open and chat_focus:
			_set_chat_focus(false)
		queue_redraw()
		return
	if id.begins_with("chat_tab_"):
		chat_tab = id.trim_prefix("chat_tab_")
		queue_redraw()
		return
	if id.begins_with("chat_quick_"):
		var qi: int = int(String(id.trim_prefix("chat_quick_")))
		if game.net != null:
			var qp: Array[String] = game.net.quick_phrases()
			if qi >= 0 and qi < qp.size():
				game.net.send_chat(qp[qi])
		return
	if id == "chat_focus":
		_set_chat_focus(not chat_focus)
		return
	if id == "chat_send":
		if game.net != null and chat_input.strip_edges() != "":
			game.net.send_chat(chat_input)
			chat_input = ""
		_set_chat_focus(false)
		queue_redraw()
		return
	if id == "dlg_act":
		game.dialogue_action(String(meta.get("act", "")))
		return
	if id == "stats_reset":
		if p != null:
			if p.reset_stats():
				toast("Очки характеристик возвращены")
			else:
				toast("Нечего сбрасывать")
			queue_redraw()
		return
	if id.begins_with("inv_tab_"):
		var nt: String = id.trim_prefix("inv_tab_")
		if inv_tab != nt:
			inv_tab = nt
			inv_filter = "all"
			inv_page = 0
			inv_filter_open = false
			_inv_deselect(false)
		if inv_search_focus:
			_set_inv_search_focus(false)
		queue_redraw()
		return
	if id == "inv_filter_toggle":
		inv_filter_open = not inv_filter_open
		queue_redraw()
		return
	if id == "inv_filter_dismiss":
		inv_filter_open = false
		queue_redraw()
		return
	if id.begins_with("inv_filter_"):
		inv_filter = id.trim_prefix("inv_filter_")
		inv_filter_open = false
		inv_page = 0
		_inv_deselect(false)
		queue_redraw()
		return
	if id == "inv_page_prev":
		inv_page = maxi(0, inv_page - 1)
		inv_filter_open = false
		_inv_deselect(false)
		queue_redraw()
		return
	if id == "inv_page_next":
		inv_page += 1
		inv_filter_open = false
		_inv_deselect(false)
		queue_redraw()
		return
	if id == "inv_search_toggle":
		inv_filter_open = false
		_set_inv_search_focus(not inv_search_focus)
		return
	if id == "inv_close_detail":
		_inv_deselect(true)
		return
	if id.begins_with("inv_pick_"):
		var key_pick: String = String(meta.get("key", ""))
		if key_pick != "":
			_inv_pick(key_pick)
		return
	if id.begins_with("inv_sword_equip_"):
		var sid_eq: String = id.trim_prefix("inv_sword_equip_")
		var err_eq: String = game.equip_sword(sid_eq)
		if err_eq != "":
			toast(err_eq)
		queue_redraw()
		return
	if id == "inv_sword_unequip":
		game.unequip_sword()
		if inv_sel.begins_with("sword:"):
			_inv_deselect(true)
		queue_redraw()
		return
	if id == "slot_pick":
		var skind: String = String(meta.get("kind", ""))
		var sid_slot: String = String(meta.get("id", ""))
		if p != null:
			if skind == "slot_more":
				_set_hotbar_more(not hotbar_more_open)
			elif skind == "fruit_held":
				held_menu_open = not held_menu_open
			elif skind == "sword":
				if p.equipped_sword != sid_slot:
					var err_sw: String = game.equip_sword(sid_slot)
					if err_sw != "":
						toast(err_sw)
					else:
						# Тап по другому мечу: экипировать и сразу включить его слот.
						var new_sw_idx: int = p.find_slot("sword", sid_slot)
						if new_sw_idx >= 0 and p.active_slot != new_sw_idx:
							p.select_slot(new_sw_idx)
				else:
					var sw_idx: int = p.find_slot("sword", sid_slot)
					if sw_idx >= 0:
						p.toggle_slot(sw_idx)
			elif skind == "fight" or skind == "fruit_eaten":
				# Toggle: тап по неактивному включает слот, повторный тап снимает его (-1).
				var target_idx: int = int(meta.get("slot", p.find_slot(skind, sid_slot)))
				if target_idx >= 0:
					p.toggle_slot(target_idx)
		queue_redraw()
		return
	if id == "inv_fruit_eat" or id == "inv_fruit_store" or id == "inv_fruit_bag" or id == "inv_fruit_drop":
		if p == null:
			return
		var where: String = String(meta.get("where", "stash"))
		var idx_f: int = int(meta.get("index", -1))
		if id == "inv_fruit_eat":
			if where == "held":
				game.eat_held_fruit()
			elif idx_f >= 0:
				game.eat_fruit_from_storage(idx_f)
		elif id == "inv_fruit_store":
			game.store_held_fruit()
		elif id == "inv_fruit_bag":
			if idx_f >= 0:
				game.take_fruit_to_bag(idx_f)
		elif id == "inv_fruit_drop":
			if where == "held":
				game.drop_held_fruit()
			elif idx_f >= 0:
				game.drop_fruit_from_storage(idx_f)
		_inv_deselect(false)
		queue_redraw()
		return
	if id.begins_with("quest_take_"):
		_quest_take(id.trim_prefix("quest_take_"))
		return
	if id.begins_with("portal_to_"):
		var pid: String = id.trim_prefix("portal_to_")
		close_modal()
		game.teleport_to_island(pid)
		return
	if id.begins_with("buy_fruit_"):
		var fid_b: String = id.trim_prefix("buy_fruit_")
		var err_b: String = game.buy_fruit(fid_b)
		if err_b != "":
			toast(err_b)
		return
	if id.begins_with("learn_"):
		var tech_l: String = id.trim_prefix("learn_")
		var err_l: String = game.learn_technique(tech_l)
		if err_l != "":
			toast(err_l)
		return
	if id.begins_with("toggle_"):
		var tech_t: String = id.trim_prefix("toggle_")
		if tech_t == "aura" or tech_t == "instinct":
			game.toggle_technique(tech_t)
		return
	if id.begins_with("boat_"):
		var boat_type: String = id.trim_prefix("boat_")
		var was_owned: bool = p != null and p.owned_boats.has(boat_type)
		var err_bt: String = game.request_boat(modal_island, boat_type)
		if err_bt != "":
			toast(err_bt)
		else:
			var info: Dictionary = Boat.type_info(boat_type)
			var bname: String = String(info.get("name", ""))
			if was_owned:
				toast("Лодка у причала: %s" % bname)
			else:
				toast("Куплено: %s · лодка у причала" % bname)
		return
	if id.begins_with("stat_"):
		var stat_name: String = id.trim_prefix("stat_")
		if p == null:
			return
		if p.stat_points <= 0:
			toast("Нет свободных очков характеристик")
		elif p.spend_stat(stat_name):
			game.save_game()
		return
	if id.begins_with("fruit_eat_"):
		var idx_e: int = int(String(id.trim_prefix("fruit_eat_")))
		if p != null and idx_e >= 0 and idx_e < p.fruit_inventory.size():
			game.eat_fruit_from_storage(idx_e)
			_clamp_fruit_page()
		return
	if id.begins_with("fruit_drop_"):
		var idx_d: int = int(String(id.trim_prefix("fruit_drop_")))
		if p != null and idx_d >= 0 and idx_d < p.fruit_inventory.size():
			game.drop_fruit_from_storage(idx_d)
			_clamp_fruit_page()
		return
	if id.begins_with("buy_sword_"):
		var sid_b: String = id.trim_prefix("buy_sword_")
		var err_sb: String = game.buy_sword(sid_b)
		if err_sb != "":
			toast(err_sb)
		return
	if id.begins_with("equip_sword_"):
		var sid_e: String = id.trim_prefix("equip_sword_")
		var err_se: String = game.equip_sword(sid_e)
		if err_se != "":
			toast(err_se)
		return
	match id:
		"attack":
			if p != null and not game.is_modal_open() and not game.dialogue_open:
				p.attack()
		"jump":
			if p != null and not game.is_modal_open() and not game.dialogue_open:
				p.try_jump()
		"dash":
			if p != null and not game.is_modal_open() and not game.dialogue_open:
				p.try_dash()
		"skill_0":
			_use_skill_slot(0)
		"skill_1":
			_use_skill_slot(1)
		"skill_2":
			_use_skill_slot(2)
		"skill_3":
			_use_skill_slot(3)
		"skill_4":
			_use_skill_slot(4)
		"interact":
			game.try_interact()
		"dialogue_talk":
			game.dialogue_action("talk")
		"dialogue_quest":
			game.dialogue_action("quest")
		"dialogue_shop":
			game.dialogue_action("shop")
		"dialogue_leave":
			game.dialogue_action("leave")
		"dialogue_home":
			game.dialogue_action("home")
		"held_eat":
			game.eat_held_fruit()
			held_menu_open = false
		"held_drop":
			game.drop_held_fruit()
			held_menu_open = false
		"held_store":
			game.store_held_fruit()
			held_menu_open = false
		"open_character":
			open_modal("character")
		"open_fruits":
			open_modal("fruits")
		"open_techniques":
			open_modal("techniques")
		"open_quest":
			open_modal("quest", game.quest_island_for_player(), "")
		"hero_izumi":
			game.switch_hero("izumi")
		"hero_akari":
			game.switch_hero("akari")
		"spin_start":
			_start_spin()
		"spin_eat":
			_spin_resolve("eat")
		"spin_store":
			_spin_resolve("store")
		"spin_drop":
			_spin_resolve("drop")
		"weapon_upgrade":
			var err_w: String = game.buy_weapon_upgrade()
			if err_w != "":
				toast(err_w)
		"heal_buy":
			var err_h: String = game.buy_heal()
			if err_h != "":
				toast(err_h)
		"fruit_page_prev":
			fruit_page = maxi(0, fruit_page - 1)
		"fruit_page_next":
			fruit_page = mini(_fruit_pages() - 1, fruit_page + 1)
		_:
			pass


func _use_skill_slot(slot: int) -> void:
	if game.is_modal_open() or game.dialogue_open or game.player == null:
		return
	game.player.use_skill(slot)


func _style_name(style_id: String) -> String:
	match style_id:
		"fight":
			return "Борьба"
		"sword":
			return "Меч"
		"fruit":
			return "Плод"
		_:
			return "Стиль"


func _inv_anim_to(target: float) -> void:
	if _inv_tween != null and _inv_tween.is_valid():
		_inv_tween.kill()
	_inv_tween = create_tween()
	_inv_tween.tween_property(self, "inv_panel_t", target, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_inv_animating = true
	_inv_anim_t = 0.0


func _inv_pick(key: String) -> void:
	if key == "":
		return
	if inv_sel == key:
		inv_sel = ""
		_inv_anim_to(0.0)
	else:
		inv_sel = key
		_inv_anim_to(1.0)
	queue_redraw()


## Закрыть панель деталей; with_anim=false — мгновенно (при смене вкладки/действии).
func _inv_deselect(with_anim: bool) -> void:
	inv_sel = ""
	if with_anim:
		_inv_anim_to(0.0)
	else:
		if _inv_tween != null and _inv_tween.is_valid():
			_inv_tween.kill()
		inv_panel_t = 0.0
		_inv_animating = false
		_inv_last_item = {}
	queue_redraw()


func _fruit_pages() -> int:
	if game == null or game.player == null:
		return 1
	return maxi(1, int(ceil(float(game.player.fruit_inventory.size()) / float(FRUIT_PAGE_SIZE))))


func _clamp_fruit_page() -> void:
	fruit_page = clampi(fruit_page, 0, _fruit_pages() - 1)


func _start_spin() -> void:
	if spin_state == "spinning" or game == null or game.player == null:
		return
	var p: Player = game.player
	var now: float = Time.get_unix_time_from_system()
	if now < p.gacha_ready_at:
		toast("Крутильщик отдыхает: %d с" % int(ceil(p.gacha_ready_at - now)))
		return
	var cost: int = game.gacha_cost()
	if p.coins < cost:
		toast("Не хватает монет: нужно %s" % _fmt(cost))
		return
	var res: Dictionary = game.perform_gacha_spin()
	if res.is_empty():
		toast("Не удалось выполнить вращение")
		return
	spin_result = res
	var fid: String = String(res.get("id", ""))
	if fid != "":
		game.grant_fruit_item(fid, true)
	spin_state = "spinning"
	spin_t = 0.0
	spin_speed = 1500.0
	land_t = 1.0


func _spin_resolve(action: String) -> void:
	if spin_result.is_empty() or game == null:
		return
	var fid: String = String(spin_result.get("id", ""))
	if action == "eat":
		if fid != "":
			game.eat_fruit_id(fid)
	elif action == "drop":
		if fid != "":
			game.drop_fruit_id(fid)
	elif action == "store":
		if fid != "":
			game.store_fruit_id(fid)
	spin_state = "idle"
	spin_t = 0.0
	spin_result = {}
	land_t = 1.0


func _modal_quest_island() -> String:
	if game == null:
		return ""
	if modal_island != "" and not WorldData.island_by_id(modal_island).is_empty():
		return modal_island
	return game.quest_island_for_player()


func _quest_take(offer_id: String) -> void:
	if game == null or game.player == null or offer_id == "":
		return
	var iid: String = _modal_quest_island()
	if iid == "":
		return
	var err: String = game.take_quest_offer(iid, offer_id)
	if err != "":
		toast(err)


# ---------------------------------------------------------------------------
# Кадровая анимация
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	# Удержание Z (Heatwave Cannon) у дракона: после 260 мс без смещения запускаем канал.
	if not pointers.is_empty() and game != null and game.player != null and game.player.current_fruit == Player.DRAGON_ID:
		var now_ms: int = Time.get_ticks_msec()
		var pkeys: Array = pointers.keys()
		for pkey in pkeys:
			var pd: Dictionary = pointers[pkey] as Dictionary
			if int(pd.get("skill", -1)) != 0 or bool(pd.get("hold_fired", false)):
				continue
			if now_ms - int(pd.get("start_ms", 0)) < 260:
				continue
			var spos: Vector2 = pd.get("start", Vector2.ZERO) as Vector2
			var cpos: Vector2 = pd.get("pos", spos) as Vector2
			if cpos.distance_to(spos) >= 28.0:
				continue
			pd["hold_fired"] = true
			pointers[pkey] = pd
			game.tap_cast_slot(0, true)
			game.clear_aim_preview()
			_redraw_overlay()
	# Плавное раскрытие/сворачивание дополнительного ряда хотбара (0.18 с).
	if _hotbar_more_animating:
		var hm_target: float = 1.0 if hotbar_more_open else 0.0
		var hm_step: float = delta / 0.18
		if hotbar_more_t < hm_target:
			hotbar_more_t = minf(hm_target, hotbar_more_t + hm_step)
		else:
			hotbar_more_t = maxf(hm_target, hotbar_more_t - hm_step)
		if is_equal_approx(hotbar_more_t, hm_target):
			hotbar_more_t = hm_target
			_hotbar_more_animating = false
			if hm_target <= 0.0:
				hotbar_more_open = false
		queue_redraw()
	# Плавная анимация выдвижной панели инвентаря — перерисовка каждый кадр 0.22 с.
	if _inv_animating:
		_inv_anim_t += delta
		queue_redraw()
		if _inv_anim_t >= 0.26:
			_inv_animating = false
	# Главное меню: пружинные кнопки и дыхание логотипа.
	if modal_kind == "menu":
		queue_redraw()
		if not _menu_anim.is_empty():
			var mkeys: Array = _menu_anim.keys()
			for mk in mkeys:
				var mv: float = float(_menu_anim[mk]) + delta / 0.34
				if mv >= 1.0:
					_menu_anim.erase(mk)
				else:
					_menu_anim[mk] = mv
	# Экран загрузки: шаги 1/3..3/3 и полоса прогресса (перерисовка только пока идёт загрузка).
	if modal_kind == "loading" and not loading_done:
		queue_redraw()
		loading_t = minf(1.0, loading_t + delta / 2.4)
		if loading_t >= 1.0:
			loading_done = true
			if game != null:
				game.finish_loading()
			queue_redraw()
	# Гача-барабан: плавное вращение и доводка только в открытом модальном окне.
	if modal_kind == "spinner" and (spin_state == "spinning" or (spin_state == "result" and land_t < 1.0)):
		_update_spinner(delta)
		queue_redraw()
	# HUD, компас, HP/энергия, монеты: dirty-проверка без строк не чаще 8 раз/с.
	_tick_accum += delta
	if _tick_accum < HUD_STATE_CHECK_INTERVAL:
		return
	delta = _tick_accum
	_tick_accum = 0.0
	var need_redraw: bool = false
	# Подпись FPS живёт в лёгком слое Overlay и не вызывает перерисовку всего HUD.
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = FPS_UPDATE_INTERVAL
		_fps_text = "FPS %d" % int(round(Engine.get_frames_per_second()))
	if not press_timers.is_empty():
		need_redraw = true
		var keys: Array = press_timers.keys()
		for key in keys:
			var t: float = float(press_timers[key]) - delta
			if t <= 0.0:
				press_timers.erase(key)
			else:
				press_timers[key] = t
	if not toasts.is_empty():
		need_redraw = true
		var i: int = toasts.size() - 1
		while i >= 0:
			var item: Dictionary = toasts[i]
			item["t"] = float(item["t"]) + delta
			if float(item["t"]) >= float(item["life"]):
				toasts.remove_at(i)
			else:
				toasts[i] = item
			i -= 1
	if held_menu_open and (game == null or game.player == null or game.player.held_fruit_id == ""):
		held_menu_open = false
		need_redraw = true
	if hotbar_more_open and (game == null or game.player == null or game.player.slot_count() <= 3):
		_set_hotbar_more(false)
		need_redraw = true
	if _state_changed() or _force_state_check:
		_force_state_check = false
		need_redraw = true
	if need_redraw:
		queue_redraw()


## Dirty-проверка HUD без создания строк/массивов в _process():
## сравнивает изменившиеся значения с кэшем и обновляет только при отличии.
func _state_changed() -> bool:
	var ch: bool = false
	if modal_kind != _c_modal_kind:
		_c_modal_kind = modal_kind
		ch = true
	if modal_island != _c_modal_island:
		_c_modal_island = modal_island
		ch = true
	if modal_npc != _c_modal_npc:
		_c_modal_npc = modal_npc
		ch = true
	if fruit_page != _c_fruit_page:
		_c_fruit_page = fruit_page
		ch = true
	if spin_state != _c_spin_state:
		_c_spin_state = spin_state
		ch = true
	var sid: String = String(spin_result.get("id", ""))
	if sid != _c_spin_id:
		_c_spin_id = sid
		ch = true
	var joy_active: bool = joy_pointer != -1
	if joy_active != _c_joy_active:
		_c_joy_active = joy_active
		ch = true
	if held_menu_open != _c_held_menu:
		_c_held_menu = held_menu_open
		ch = true
	if hotbar_more_open != _c_hotbar_more:
		_c_hotbar_more = hotbar_more_open
		ch = true
	var aslot: int = _active_skill_pointer_slot()
	if aslot != _c_active_slot_ptr:
		_c_active_slot_ptr = aslot
		ch = true
	if inv_tab != _c_inv_tab:
		_c_inv_tab = inv_tab
		ch = true
	if inv_filter != _c_inv_filter:
		_c_inv_filter = inv_filter
		ch = true
	if inv_filter_open != _c_inv_filter_open:
		_c_inv_filter_open = inv_filter_open
		ch = true
	if inv_page != _c_inv_page:
		_c_inv_page = inv_page
		ch = true
	if inv_search != _c_inv_search:
		_c_inv_search = inv_search
		ch = true
	if inv_search_focus != _c_inv_search_focus:
		_c_inv_search_focus = inv_search_focus
		ch = true
	if inv_sel != _c_inv_sel:
		_c_inv_sel = inv_sel
		ch = true
	var inv_q: int = int(round(inv_panel_t * 20.0))
	if inv_q != _c_inv_panel_q:
		_c_inv_panel_q = inv_q
		ch = true
	if game == null:
		return ch
	if game.game_started != _c_game_started:
		_c_game_started = game.game_started
		ch = true
	if game.interaction_hint != _c_hint:
		_c_hint = game.interaction_hint
		ch = true
	if game.compass_island_id != _c_compass_id:
		_c_compass_id = game.compass_island_id
		ch = true
	if game.active_quest_id != _c_quest_id:
		_c_quest_id = game.active_quest_id
		ch = true
	if game.active_quest_island != _c_quest_island:
		_c_quest_island = game.active_quest_island
		ch = true
	if game.quest_progress != _c_quest_prog:
		_c_quest_prog = game.quest_progress
		ch = true
	if game.quest_target != _c_quest_target:
		_c_quest_target = game.quest_target
		ch = true
	if game.completed_quests != _c_completed:
		_c_completed = game.completed_quests.duplicate()
		ch = true
	if game.dialogue_open != _c_dialogue_open:
		_c_dialogue_open = game.dialogue_open
		ch = true
	if game.dialogue_role != _c_dialogue_role:
		_c_dialogue_role = game.dialogue_role
		ch = true
	if game.dialogue_name != _c_dialogue_name:
		_c_dialogue_name = game.dialogue_name
		ch = true
	if game.dialogue_line != _c_dialogue_line:
		_c_dialogue_line = game.dialogue_line
		ch = true
	var p: Player = game.player
	if p != null:
		if not _c_has_player:
			_c_has_player = true
			ch = true
		if p.level != _c_level:
			_c_level = p.level
			ch = true
		var hpq: int = int(ceil(p.hp))
		if hpq != _c_hp_q:
			_c_hp_q = hpq
			ch = true
		var mhpq: int = int(round(p.max_hp))
		if mhpq != _c_max_hp_q:
			_c_max_hp_q = mhpq
			ch = true
		if p.coins != _c_coins:
			_c_coins = p.coins
			ch = true
		var xpv: int = int(p.xp)
		if xpv != _c_xp:
			_c_xp = xpv
			ch = true
		var xpn: int = p.xp_to_next()
		if xpn != _c_xp_next:
			_c_xp_next = xpn
			ch = true
		if p.faction != _c_faction:
			_c_faction = p.faction
			ch = true
		if p.selected_hero != _c_hero:
			_c_hero = p.selected_hero
			ch = true
		if p.stat_points != _c_stat_points:
			_c_stat_points = p.stat_points
			ch = true
		if p.stats != _c_stats:
			_c_stats = p.stats.duplicate(true)
			ch = true
		if p.current_fruit != _c_cur_fruit:
			_c_cur_fruit = p.current_fruit
			ch = true
		if p.eaten_fruit_id != _c_eaten_fruit:
			_c_eaten_fruit = p.eaten_fruit_id
			ch = true
		if p.held_fruit_id != _c_held_fruit:
			_c_held_fruit = p.held_fruit_id
			ch = true
		if p.active_slot != _c_active_slot:
			_c_active_slot = p.active_slot
			ch = true
		if p.equipped_sword != _c_equipped_sword:
			_c_equipped_sword = p.equipped_sword
			ch = true
		if p.owned_swords != _c_owned_swords:
			_c_owned_swords = p.owned_swords.duplicate()
			ch = true
		var smq: int = int(round(p.sword_mastery))
		if smq != _c_sword_mastery_q:
			_c_sword_mastery_q = smq
			ch = true
		var scdq: int = 0
		for i in range(p.sword_skill_cd.size()):
			scdq = scdq * 131 + int(round(float(p.sword_skill_cd[i]) * 20.0))
		if scdq != _c_sword_cd_q:
			_c_sword_cd_q = scdq
			ch = true
		if p.fruit_mastery != _c_fruit_mastery:
			_c_fruit_mastery = p.fruit_mastery.duplicate(true)
			ch = true
		if p.fruit_inventory != _c_fruit_inv:
			_c_fruit_inv = p.fruit_inventory.duplicate()
			ch = true
		if p.owned_boats != _c_owned_boats:
			_c_owned_boats = p.owned_boats.duplicate()
			ch = true
		if p.active_boat_type != _c_active_boat:
			_c_active_boat = p.active_boat_type
			ch = true
		if p.techniques != _c_techniques:
			_c_techniques = p.techniques.duplicate(true)
			ch = true
		if p.aura_active != _c_aura:
			_c_aura = p.aura_active
			ch = true
		if p.instinct_active != _c_instinct:
			_c_instinct = p.instinct_active
			ch = true
		if p.weapon_level != _c_weapon_level:
			_c_weapon_level = p.weapon_level
			ch = true
		if p.active_quest != _c_active_quest:
			_c_active_quest = p.active_quest
			ch = true
		if p.in_boat != _c_in_boat:
			_c_in_boat = p.in_boat
			ch = true
		var skcdq: int = 0
		for i in range(p.skill_cd.size()):
			skcdq = skcdq * 131 + int(round(float(p.skill_cd[i]) * 20.0))
		if skcdq != _c_skill_cd_q:
			_c_skill_cd_q = skcdq
			ch = true
		var fq: int = int(round(p.fury * 20.0))
		if fq != _c_fury_q:
			_c_fury_q = fq
			ch = true
		var eq: int = int(round(p.energy * 20.0))
		if eq != _c_energy_q:
			_c_energy_q = eq
			ch = true
		if p.dragon_form != _c_dragon_form:
			_c_dragon_form = p.dragon_form
			ch = true
		if p.attack_held != _c_attack_held:
			_c_attack_held = p.attack_held
			ch = true
		if p.current_fruit == Player.DRAGON_ID and p.fury >= Player.FURY_MAX:
			var faq: int = int(Time.get_ticks_msec() / 85)
			if faq != _c_fury_anim_q:
				_c_fury_anim_q = faq
				ch = true
		elif _c_fury_anim_q != -1:
			_c_fury_anim_q = -1
		# Стрелка компаса и дистанция рисуются лёгким слоем Overlay,
		# поэтому позиция игрока больше не вызывает перерисовку всего HUD.
		# Здесь только редкая смена ближайшего острова для плашки названия.
		var nid: String = game._nearest_island_id(p.global_position)
		if nid != _c_near_island:
			_c_near_island = nid
			ch = true
		if p.dead != _c_dead:
			_c_dead = p.dead
			ch = true
	else:
		_c_has_player = false
	if auth_mode != _c_auth_mode:
		_c_auth_mode = auth_mode
		ch = true
	if auth_focus != _c_auth_focus:
		_c_auth_focus = auth_focus
		ch = true
	if auth_show_pass != _c_auth_show_pass:
		_c_auth_show_pass = auth_show_pass
		ch = true
	if auth_error != _c_auth_error:
		_c_auth_error = auth_error
		ch = true
	var lq: int = int(loading_t * 30.0)
	if lq != _c_loading_q:
		_c_loading_q = lq
		ch = true
	if chat_open != _c_chat_open:
		_c_chat_open = chat_open
		ch = true
	if chat_tab != _c_chat_tab:
		_c_chat_tab = chat_tab
		ch = true
	if chat_input != _c_chat_input:
		_c_chat_input = chat_input
		ch = true
	if chat_focus != _c_chat_focus:
		_c_chat_focus = chat_focus
		ch = true
	if online_focus != _c_online_focus:
		_c_online_focus = online_focus
		ch = true
	if online_msg != _c_online_msg:
		_c_online_msg = online_msg
		ch = true
	var on_empty: bool = online_code.is_empty()
	if on_empty != _c_online_empty:
		_c_online_empty = on_empty
		ch = true
	var net: NetManager = game.net
	if net != null:
		if net.player_pvp_active != _c_net_pvp:
			_c_net_pvp = net.player_pvp_active
			ch = true
		var pcq: int = int(ceil(net.player_pvp_countdown * 2.0))
		if pcq != _c_net_pvp_cd:
			_c_net_pvp_cd = pcq
			ch = true
		var ctq: int = int(ceil(net.combat_time_left * 2.0))
		if ctq != _c_net_combat:
			_c_net_combat = ctq
			ch = true
		if net.bounty != _c_net_bounty:
			_c_net_bounty = net.bounty
			ch = true
		if net.honor != _c_net_honor:
			_c_net_honor = net.honor
			ch = true
		if net.duel_wins != _c_duel_wins:
			_c_duel_wins = net.duel_wins
			ch = true
		if net.online != _c_net_online:
			_c_net_online = net.online
			ch = true
		if net.room_code != _c_net_room:
			_c_net_room = net.room_code
			ch = true
		var cn: int = net.chat_lines.size()
		if cn != _c_net_chat_n:
			_c_net_chat_n = cn
			ch = true
		var rn: int = 1 + net.rivals.size() + net.remote_players.size()
		if rn != _c_net_rivals_n:
			_c_net_rivals_n = rn
			ch = true
		var ntq: int = int(net.time * 4.0)
		if ntq != _c_net_time_q:
			_c_net_time_q = ntq
			ch = true
	return ch


func _update_spinner(delta: float) -> void:
	if modal_kind != "spinner":
		return
	if spin_state == "spinning":
		spin_t += delta
		var k: float = clampf(spin_t / 1.25, 0.0, 1.0)
		spin_speed = lerpf(1500.0, 240.0, k * k)
		drum_offset = fposmod(drum_offset + spin_speed * delta, STRIP_W)
		if spin_t >= 1.25:
			spin_state = "result"
			_land_drum()
	elif spin_state == "result" and land_t < 1.0:
		land_t = minf(1.0, land_t + delta / 0.26)
		var e: float = 1.0 - pow(1.0 - land_t, 3.0)
		drum_offset = fposmod(lerpf(land_from, land_to, e), STRIP_W)


func _land_drum() -> void:
	var rarity: String = String(spin_result.get("rarity", "common"))
	var cells: Array[Dictionary] = _strip_cells()
	var best_i: int = 0
	var best_d: float = 1.0e12
	for i in range(cells.size()):
		if String(cells[i].get("rarity", "")) != rarity:
			continue
		var d: float = fposmod(float(i) * CELL_W - drum_offset, STRIP_W)
		if d < 1.0:
			d = STRIP_W
		if d < best_d:
			best_d = d
			best_i = i
	if best_d > 1.0e11:
		best_d = 0.0
		best_i = 0
	if best_d < 460.0:
		best_d += STRIP_W
	land_from = drum_offset
	land_to = drum_offset + best_d
	land_t = 0.0
	drum_offset = fposmod(float(best_i) * CELL_W, STRIP_W) if best_d == 0.0 else drum_offset


func _strip_cells() -> Array[Dictionary]:
	var pools: Dictionary = {}
	var all_fruits: Dictionary = FruitData.fruits()
	for key in all_fruits.keys():
		var fd: Dictionary = all_fruits[key] as Dictionary
		var r: String = String(fd.get("rarity", "common"))
		if not pools.has(r):
			pools[r] = []
		var arr: Array = pools[r] as Array
		arr.append(String(key))
		pools[r] = arr
	var counters: Dictionary = {}
	var cells: Array[Dictionary] = []
	for i in range(STRIP_RARITIES.size()):
		var rarity: String = String(STRIP_RARITIES[i])
		var pool: Array = pools.get(rarity, []) as Array
		var c: int = int(counters.get(rarity, 0))
		var fid: String = "whirlwind"
		if pool.size() > 0:
			fid = String(pool[c % pool.size()])
		counters[rarity] = c + 1
		cells.append({"rarity": rarity, "fruit_id": fid})
	return cells


# ---------------------------------------------------------------------------
# Общие помощники отрисовки
# ---------------------------------------------------------------------------

func _pal() -> Dictionary:
	return WorldData.palette()


func _now_t() -> float:
	return float(Time.get_ticks_msec()) * 0.001


## Плотные карточки без stroke-рамок: параметры border/border_w оставлены
## для совместимости вызовов, но не рисуются.
func _sb_flat(bg: Color, radius: int, _border: Color = Color(0.0, 0.0, 0.0, 0.0), _border_w: int = 0, shadow: Color = Color(0.0, 0.0, 0.0, 0.0), shadow_size: int = 0, shadow_off: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	# Кэш StyleBoxFlat по целочисленному ключу: никаких StyleBoxFlat.new() в _draw().
	var key: int = bg.to_rgba32()
	key = key * 131 + radius
	if shadow_size > 0:
		key = key * 131 + shadow_size
		key = key * 131 + shadow.to_rgba32()
		key = key * 131 + int(shadow_off.x)
		key = key * 131 + int(shadow_off.y)
	var found: StyleBoxFlat = _sb_cache.get(key, null) as StyleBoxFlat
	if found != null:
		return found
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	if shadow_size > 0:
		sb.shadow_color = shadow
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_off
	_sb_cache[key] = sb
	return sb


func _card(rect: Rect2, bg: Color, radius: int = 22, border: Color = Color(0.0, 0.0, 0.0, 0.0), border_w: int = 0, shadow: Color = Color(0.0, 0.0, 0.0, 0.0), shadow_size: int = 0, shadow_off: Vector2 = Vector2.ZERO) -> void:
	draw_style_box(_sb_flat(bg, radius, border, border_w, shadow, shadow_size, shadow_off), rect)


func _label(pos: Vector2, text: String, fsize: int, color: Color, halign: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if text == "":
		return
	var f: Font = ThemeDB.fallback_font
	var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var x: float = pos.x
	if halign == HORIZONTAL_ALIGNMENT_CENTER:
		x -= tw * 0.5
	elif halign == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= tw
	draw_string(f, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)


func _label_rect(rect: Rect2, text: String, fsize: int, color: Color, halign: int = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if text == "":
		return
	var f: Font = ThemeDB.fallback_font
	var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var x: float = rect.position.x + (rect.size.x - tw) * 0.5
	if halign == HORIZONTAL_ALIGNMENT_LEFT:
		x = rect.position.x
	elif halign == HORIZONTAL_ALIGNMENT_RIGHT:
		x = rect.end.x - tw
	draw_string(f, Vector2(x, rect.position.y + rect.size.y * 0.5 + float(fsize) * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)


func _wrap(rect: Rect2, text: String, fsize: int, color: Color, max_lines: int = -1, halign: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if text == "":
		return
	var f: Font = ThemeDB.fallback_font
	draw_multiline_string(f, Vector2(rect.position.x, rect.position.y + float(fsize)), text, halign, rect.size.x, fsize, max_lines, color)


func _tw(text: String, fsize: int) -> float:
	var f: Font = ThemeDB.fallback_font
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x


func _fit_text(text: String, fsize: int, max_w: float) -> String:
	var f: Font = ThemeDB.fallback_font
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return text
	var out: String = text
	while out.length() > 1 and f.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
		out = out.substr(0, out.length() - 1)
	return out + "…"


func _split_two_lines(text: String, fsize: int, max_w: float) -> Array[String]:
	var f: Font = ThemeDB.fallback_font
	var words: PackedStringArray = text.split(" ", false)
	var lines: Array[String] = [""]
	for word in words:
		var wd: String = String(word)
		var cur: String = lines[lines.size() - 1]
		var cand: String = wd if cur == "" else cur + " " + wd
		if f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w or cur == "":
			lines[lines.size() - 1] = cand
		elif lines.size() < 2:
			lines.append(wd)
		else:
			lines[1] = lines[1] + " " + wd
	return lines


func _fmt(n: int) -> String:
	var neg: bool = n < 0
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3, 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	if neg:
		out = "-" + out
	return out


func _press_scale(id: String) -> float:
	var t: float = float(press_timers.get(id, 0.0))
	if t <= 0.0:
		return 1.0
	var k: float = clampf(t / 0.16, 0.0, 1.0)
	return 1.0 - 0.045 * k


var _base_center: Vector2 = Vector2.ZERO
var _base_scale: float = 1.0


func _apply_base_tf() -> void:
	draw_set_transform(_base_center * (1.0 - _base_scale), 0.0, Vector2(_base_scale, _base_scale))


func _begin_scale(center: Vector2, s: float) -> void:
	var bs: float = _base_scale
	var eff_s: float = bs * s
	var eff_pos: Vector2 = _base_center * (1.0 - bs) + bs * center * (1.0 - s)
	draw_set_transform(eff_pos, 0.0, Vector2(eff_s, eff_s))


func _end_scale() -> void:
	_apply_base_tf()


func _ellipse(center: Vector2, rx: float, ry: float, color: Color, steps: int = 14) -> void:
	var st: int = clampi(steps, 8, 16)
	if _ellipse_pts.size() != st:
		_ellipse_pts.resize(st)
	for i in range(st):
		var a: float = TAU * float(i) / float(st)
		_ellipse_pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	draw_colored_polygon(_ellipse_pts, color)


# ---------------------------------------------------------------------------
# Отрисовка: корень
# ---------------------------------------------------------------------------

func _draw() -> void:
	hot_regions.clear()
	if game == null:
		return
	var pal: Dictionary = _pal()
	_base_center = Vector2.ZERO
	_base_scale = 1.0
	_end_scale()
	if modal_kind == "auth":
		_draw_auth_screen(pal)
		_draw_toasts(pal)
		return
	if modal_kind == "menu":
		_draw_menu_screen(pal)
		_draw_toasts(pal)
		return
	if modal_kind == "loading":
		_draw_loading_screen(pal)
		_draw_toasts(pal)
		return
	if not game.game_started:
		# До старта игры HUD скрыт: показываем только экран выбора комнаты/настроек.
		if modal_kind != "":
			_draw_modal_layer(pal)
		_draw_toasts(pal)
		return
	var interactive: bool = modal_kind == ""
	_draw_hud(pal, interactive)
	if modal_kind != "":
		_draw_modal_layer(pal)
	_base_center = Vector2.ZERO
	_base_scale = 1.0
	_end_scale()
	_draw_toasts(pal)


# ---------------------------------------------------------------------------
# Статичный HUD
# ---------------------------------------------------------------------------

func _draw_hud(pal: Dictionary, interactive: bool) -> void:
	if game.player == null:
		return
	var p: Player = game.player
	var sw: float = size.x
	var sh: float = size.y
	var card: Color = pal["card"] as Color
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var accent: Color = pal["accent"] as Color
	var shadow: Color = pal["shadow"] as Color
	var started: bool = game.game_started

	# --- Левая компактная колонка: компас, FPS и джойстик рисует лёгкий слой Overlay ---
	var col_x: float = 14.0
	var info_rect: Rect2 = Rect2(col_x, 132.0, 176.0, 40.0)
	_card(info_rect, card, 8, Color(0.0, 0.0, 0.0, 0.0), 0, shadow, 4, Vector2(0.0, 2.0))
	_label(Vector2(col_x + 10.0, info_rect.position.y + 26.0), "Ур. %d" % p.level, 15, text)
	var coin_txt: String = _fmt(p.coins)
	var ctw: float = _tw(coin_txt, 13)
	_label(Vector2(info_rect.end.x - 10.0, info_rect.position.y + 26.0), coin_txt, 13, Color("#C98A12"), HORIZONTAL_ALIGNMENT_RIGHT)
	var coin_c: Vector2 = Vector2(info_rect.end.x - 10.0 - ctw - 10.0, info_rect.position.y + 21.0)
	draw_circle(coin_c, 6.0, Color("#F2C14E"))
	draw_arc(coin_c, 6.0, 0.0, TAU, 12, Color("#B57A14"), 1.4, false)
	draw_circle(coin_c, 2.0, Color("#FFF1B8"))
	var menu_interactive: bool = interactive and started
	_draw_big_menu_button(Rect2(col_x, 180.0, 176.0, 52.0), "open_stats", "Статы", pal, menu_interactive, p.stat_points > 0, Color("#F2C14E"))
	_draw_big_menu_button(Rect2(col_x, 240.0, 176.0, 52.0), "open_inventory", "Вещи", pal, menu_interactive, p.owned_swords.size() > 0 or p.fruit_inventory.size() > 0, accent)

	if not started:
		return

	# --- Кинематографичный диалог: нижний хотбар и боевые кнопки скрыты ---
	if game.dialogue_open:
		_draw_dialogue_card(pal)
		return

	# --- Стартовая карточка выбора фракции (только пока фракция не выбрана) ---
	if interactive and p.faction == "":
		_draw_faction_prompt(pal, interactive)

	# --- PvP-пилюля, звание, плашка боя и компактный чат ---
	_draw_pvp_widgets(pal, interactive)
	_draw_island_plate(pal)
	_draw_chat(pal, interactive)

	# --- Тонкие полоски Здоровья и Энергии + Fury Meter + компактный хотбар ---
	_draw_vital_bars(pal, p)
	if p.current_fruit == Player.DRAGON_ID:
		_draw_fury_bar(pal, p)
	_draw_hotbar(pal, interactive)
	_draw_held_menu(pal, interactive)

	# --- Кнопки действий ---
	var hint: String = game.interaction_hint if interactive else ""
	# Z/X/C только для реальных навыков: 0 — скрыты все, меч — Z/X, съеденный плод — все три.
	var skill_count: int = p.get_active_skill_count()
	for si in range(skill_count):
		var sc_center: Vector2 = _skill_slot_center(si)
		_draw_skill_button(sc_center.x, sc_center.y, si, String(SKILL_KEYS[si]), pal, interactive)
	_draw_action_button(sw - 196.0, sh - 224.0, 40.0, "interact", "interact", "Действие", pal, interactive and hint != "", hint != "")
	_draw_action_button(sw - 302.0, sh - 94.0, 36.0, "dash", "dash", "Рывок", pal, interactive)
	_draw_action_button(sw - 206.0, sh - 104.0, 40.0, "jump", "jump", "Прыжок", pal, interactive)
	_draw_action_button(sw - 96.0, sh - 100.0, 56.0, "attack", "attack", "Удар", pal, interactive, p.attack_held)

	# --- Подсказка взаимодействия ---
	if hint != "":
		_draw_hint(pal, hint, Vector2(sw - 196.0, sh - 293.0))
	# Кольцо прицеливания и «Отмена» рисует лёгкий слой Overlay.


func _draw_vital_bars(pal: Dictionary, p: Player) -> void:
	var sw: float = size.x
	var sh: float = size.y
	var gap: float = 10.0
	var bw: float = 158.0
	var total_w: float = bw * 2.0 + gap
	var x0: float = (sw - total_w) * 0.5
	var y: float = sh - 78.0
	var bg_col: Color = pal["active"] as Color
	# Здоровье
	var hp_ratio: float = clampf(p.hp / maxf(p.max_hp, 1.0), 0.0, 1.0)
	_label(Vector2(x0, y - 4.0), "Здоровье %d/%d" % [int(ceil(p.hp)), int(round(p.max_hp))], 10, pal["muted"] as Color)
	_card(Rect2(x0, y, bw, 8.0), bg_col, 4)
	var hp_col: Color = pal["good"] as Color
	if hp_ratio <= 0.3:
		hp_col = pal["danger"] as Color
	if hp_ratio > 0.0:
		_card(Rect2(x0, y, maxf(8.0, bw * hp_ratio), 8.0), hp_col, 4)
	# Энергия: у дракона — реальный запас 0..100, у остальных — готовность навыков.
	var en_ratio: float = _energy_ratio(p)
	var ex: float = x0 + bw + gap
	var en_txt: String = "Энергия %d%%" % int(round(en_ratio * 100.0))
	if p.current_fruit == Player.DRAGON_ID:
		en_txt = "Энергия %d/%d" % [int(round(p.energy)), int(round(p.max_energy))]
	_label(Vector2(ex, y - 4.0), en_txt, 10, pal["muted"] as Color)
	_card(Rect2(ex, y, bw, 8.0), bg_col, 4)
	if en_ratio > 0.0:
		_card(Rect2(ex, y, maxf(8.0, bw * en_ratio), 8.0), pal["azure"] as Color, 4)


## Двухступенчатый Fury Meter дракона: оранжевый до 50, красный 50..100,
## на 100% — анимированная радуга. Все цвета статичны, кроме rainbow-сегментов.
func _draw_fury_bar(pal: Dictionary, p: Player) -> void:
	var sw: float = size.x
	var sh: float = size.y
	var bw: float = 220.0
	var bh: float = 10.0
	var x0: float = (sw - bw) * 0.5 - 14.0
	var max_x: float = sw - 528.0 - bw - 8.0
	if x0 > max_x:
		x0 = maxf(12.0, max_x)
	var y: float = sh - 132.0
	var fv: float = clampf(p.fury, 0.0, Player.FURY_MAX)
	var frac: float = fv / Player.FURY_MAX
	_card(Rect2(x0, y, bw, bh), pal["active"] as Color, 5)
	if frac > 0.001:
		if fv >= Player.FURY_MAX:
			var segs: int = 12
			var seg_w: float = bw / float(segs)
			var hue_base: float = fposmod(float(Time.get_ticks_msec()) * 0.00035, 1.0)
			var i: int = 0
			while i < segs:
				var hue: float = fposmod(hue_base + float(i) / float(segs), 1.0)
				draw_rect(Rect2(x0 + float(i) * seg_w + 1.0, y + 1.0, seg_w - 1.0, bh - 2.0), Color.from_hsv(hue, 0.82, 1.0, 1.0))
				i += 1
		else:
			var fill_w: float = maxf(10.0, bw * frac)
			_card(Rect2(x0, y, fill_w, bh), Color("#FF9438"), 5)
			if fv > Player.FURY_ORANGE:
				var red_w: float = maxf(10.0, bw * (fv - Player.FURY_ORANGE) / Player.FURY_MAX)
				_card(Rect2(x0 + bw * 0.5 - 5.0, y, red_w + 5.0, bh), Color("#FF3B2E"), 5)
	# Отметка порога Hybrid (50%).
	draw_rect(Rect2(x0 + bw * 0.5 - 1.0, y - 1.0, 2.0, bh + 2.0), Color(0.04, 0.045, 0.058, 0.82))
	var f_txt: String = "Fury %d%%" % int(round(fv))
	var form_txt: String = "База"
	var form_col: Color = pal["muted"] as Color
	if p.dragon_form == Player.FORM_HYBRID:
		form_txt = "Draconic Blood"
		form_col = Color("#FF9438")
	elif p.dragon_form == Player.FORM_EAST:
		form_txt = "Monarch's Scales"
		form_col = Color("#FFE066")
	var f_col: Color = pal["text"] as Color
	if fv >= Player.FURY_MAX:
		f_col = Color("#FFE066")
	elif fv >= Player.FURY_ORANGE:
		f_col = Color("#FF6A52")
	elif fv > 0.0:
		f_col = Color("#FFB06A")
	_label(Vector2(x0, y - 6.0), f_txt, 10, f_col)
	_label(Vector2(x0 + bw, y - 6.0), form_txt, 10, form_col, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_big_menu_button(rect: Rect2, id: String, label: String, pal: Dictionary, interactive: bool, dot: bool, dot_color: Color) -> void:
	var ps: float = _press_scale(id)
	_begin_scale(rect.get_center(), ps)
	_card(rect, pal["card"] as Color, 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 6, Vector2(0.0, 3.0))
	_label_rect(rect, label, 19, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	if dot:
		draw_circle(Vector2(rect.end.x - 15.0, rect.position.y + 15.0), 5.0, dot_color)
	_end_scale()
	if interactive:
		_push_region(id, rect)


# ---------------------------------------------------------------------------
# Хотбар [1]-[4], меню плода в сумке, диалоговая карточка, прицел
# ---------------------------------------------------------------------------

func _slot_tex(asset_name: String) -> Texture2D:
	if _slot_tex_cache.has(asset_name):
		return _slot_tex_cache[asset_name] as Texture2D
	var tex: Texture2D = null
	var path: String = "res://assets/%s.png" % asset_name
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_slot_tex_cache[asset_name] = tex
	return tex


func _set_hotbar_more(open: bool) -> void:
	hotbar_more_open = open
	_hotbar_more_animating = true
	queue_redraw()


func _hotbar_style(active: bool) -> StyleBoxFlat:
	if _hotbar_sb_idle == null:
		_hotbar_sb_idle = StyleBoxFlat.new()
		_hotbar_sb_idle.bg_color = Color("#0A0B0E")
		_hotbar_sb_idle.set_corner_radius_all(12)
		_hotbar_sb_idle.set_border_width_all(0)
		_hotbar_sb_active = StyleBoxFlat.new()
		_hotbar_sb_active.bg_color = Color("#232733")
		_hotbar_sb_active.set_corner_radius_all(12)
		_hotbar_sb_active.set_border_width_all(0)
	return _hotbar_sb_active if active else _hotbar_sb_idle


func _draw_hotbar(pal: Dictionary, interactive: bool) -> void:
	var p: Player = game.player
	if p == null:
		return
	_refresh_hotbar_cache(p)
	var n: int = _hotbar_count
	if n <= 0:
		return
	var sw: float = size.x
	var sh: float = size.y
	var cell: float = 52.0
	var gap: float = 6.0
	var has_more: bool = n > 3
	var bottom_n: int = 4 if has_more else n
	var total_w: float = float(bottom_n) * cell + float(bottom_n - 1) * gap
	var x0: float = (sw - total_w) * 0.5
	var y: float = sh - 60.0
	# Нижний ряд: слоты 1..3 (или все, если их <= 3) и 4-й квадрат «...» только при слотах > 3.
	for i in range(bottom_n):
		var r: Rect2 = Rect2(x0 + float(i) * (cell + gap), y, cell, cell)
		if i < 3 and i < n:
			_draw_hotbar_slot(r, pal, i, _hotbar_kind[i], _hotbar_id[i], p, interactive, 1.0)
		elif has_more:
			_draw_hotbar_more_cell(r, pal, interactive)
	# Второй ряд из 4 квадратиков прямо над нижним хотбаром (зазор 6 px), плавное раскрытие.
	if hotbar_more_t > 0.01 and has_more:
		var extra_n: int = mini(4, n - 3)
		var et: float = clampf(hotbar_more_t, 0.0, 1.0)
		var ease_t: float = 1.0 - (1.0 - et) * (1.0 - et)
		var row_y: float = y - cell - gap + (1.0 - ease_t) * 16.0
		for j in range(extra_n):
			var r2: Rect2 = Rect2(x0 + float(j) * (cell + gap), row_y, cell, cell)
			_draw_hotbar_slot(r2, pal, 3 + j, _hotbar_kind[3 + j], _hotbar_id[3 + j], p, interactive and et > 0.85, et)


func _draw_hotbar_slot(r: Rect2, pal: Dictionary, idx: int, kind: String, sid: String, p: Player, interactive: bool, alpha: float = 1.0) -> void:
	var is_active: bool = p.active_slot == idx
	if kind == "fruit_held":
		is_active = held_menu_open
	var rid: String = "slot_pick_%d" % idx
	var ps: float = _press_scale(rid)
	_begin_scale(r.get_center(), ps)
	# Нарисованные чёрные квадратики из hotbar_raw (128x128, rounded-маска r=24) без светлого фона.
	var full_tex: Texture2D = null
	if kind == "fight":
		full_tex = _slot_tex("slot_melee")
	elif kind == "fruit_eaten" and sid == "flame":
		full_tex = _slot_tex("icon_flame_fruit")
	var base_tex: Texture2D = _slot_tex("slot_empty")
	var tint: Color = Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0))
	if is_active:
		tint = Color(1.18, 1.24, 1.36, clampf(alpha, 0.0, 1.0))
	if full_tex != null:
		draw_texture_rect(full_tex, r, false, tint)
	elif base_tex != null:
		draw_texture_rect(base_tex, r, false, tint)
	else:
		draw_style_box(_hotbar_style(is_active), r)
	var ic: Vector2 = r.get_center()
	var icon_size: float = r.size.x * 0.58
	if full_tex == null:
		match kind:
			"fight":
				_draw_hotbar_fist(ic, icon_size * 0.52, Color("#F5F7FA"))
			"sword":
				SwordVisuals.draw_sword_icon(self, sid, ic, icon_size + 2.0, _now_t())
			"fruit_eaten":
				if sid == "flame":
					FruitVisuals.draw_fruit_icon(self, sid, ic, icon_size, _now_t())
				elif sid == "ice":
					_draw_hotbar_ice(ic, icon_size * 0.52)
				else:
					FruitVisuals.draw_fruit_icon(self, sid, ic, icon_size, _now_t())
			"fruit_held":
				FruitVisuals.draw_fruit_icon(self, sid, ic, icon_size, _now_t())
			_:
				pass
	# Номер слота в маленьком кружке.
	var azure: Color = pal["azure"] as Color
	var text_col: Color = pal["text"] as Color
	var nb: Vector2 = Vector2(r.position.x + 11.0, r.position.y + 11.0)
	draw_circle(nb, 7.0, azure if is_active else Color(0.04, 0.045, 0.058, 0.88))
	_label(Vector2(nb.x, nb.y + 3.2), str(idx + 1), 9, pal["on_accent"] as Color if is_active else text_col, HORIZONTAL_ALIGNMENT_CENTER)
	_end_scale()
	if interactive and alpha > 0.5:
		_push_region("slot_pick", r, {"kind": kind, "id": sid, "slot": idx})


func _draw_hotbar_more_cell(r: Rect2, pal: Dictionary, interactive: bool) -> void:
	var id_press: String = "slot_pick_more"
	var ps: float = _press_scale(id_press)
	_begin_scale(r.get_center(), ps)
	var more_tex: Texture2D = _slot_tex("slot_more")
	if more_tex != null:
		var tint: Color = Color(1.0, 1.0, 1.0, 1.0)
		if hotbar_more_open:
			tint = Color(1.18, 1.24, 1.36, 1.0)
		draw_texture_rect(more_tex, r, false, tint)
	else:
		draw_style_box(_hotbar_style(hotbar_more_open), r)
		var c: Vector2 = r.get_center()
		var col: Color = pal["text"] as Color
		draw_circle(c + Vector2(-8.0, 0.0), 2.8, col)
		draw_circle(c, 2.8, col)
		draw_circle(c + Vector2(8.0, 0.0), 2.8, col)
	_end_scale()
	if interactive:
		_push_region("slot_pick", r, {"kind": "slot_more", "id": ""})


func _draw_hotbar_fist(center: Vector2, size: float, col: Color) -> void:
	# Белый кулак для слота «Борьба» (процедурная иконка без светлой подложки).
	var s: float = size / 24.0
	draw_circle(center + Vector2(0.0, 3.0) * s, 9.0 * s, col)
	draw_rect(Rect2(center + Vector2(-10.0, -3.0) * s, Vector2(20.0, 8.0) * s), col)
	for k in range(4):
		var fx: float = -8.5 + float(k) * 5.4
		var fh: float = 12.0 if k == 1 or k == 2 else 10.0
		draw_circle(center + Vector2(fx, -5.0) * s, 2.7 * s, col)
		draw_rect(Rect2(center + Vector2(fx - 2.5, -5.0 - fh * 0.5) * s, Vector2(5.0, fh) * s), col)
	draw_line(center + Vector2(-11.0, -1.0) * s, center + Vector2(-5.0, 3.0) * s, col, 4.2 * s, false)
	draw_rect(Rect2(center + Vector2(-8.0, 9.0) * s, Vector2(16.0, 5.0) * s), col)


func _draw_hotbar_ice(center: Vector2, size: float) -> void:
	# Ледяной кристальный трезубец #7CE8FF / #E6FBFF.
	var s: float = size / 14.0
	draw_line(center + Vector2(0.0, 12.0) * s, center + Vector2(0.0, -10.0) * s, Color("#7CE8FF"), 3.2 * s, false)
	draw_line(center + Vector2(-9.0, -2.0) * s, center + Vector2(9.0, -2.0) * s, Color("#7CE8FF"), 2.8 * s, false)
	draw_line(center + Vector2(-9.0, -2.0) * s, center + Vector2(-9.0, -11.0) * s, Color("#7CE8FF"), 2.8 * s, false)
	draw_line(center + Vector2(9.0, -2.0) * s, center + Vector2(9.0, -11.0) * s, Color("#7CE8FF"), 2.8 * s, false)
	draw_circle(center + Vector2(0.0, -11.0) * s, 3.0 * s, Color("#E6FBFF"))
	draw_circle(center + Vector2(-9.0, -12.0) * s, 2.6 * s, Color("#E6FBFF"))
	draw_circle(center + Vector2(9.0, -12.0) * s, 2.6 * s, Color("#E6FBFF"))
	draw_circle(center + Vector2(0.0, -11.0) * s, 1.3 * s, Color("#7CE8FF"))


func _draw_held_menu(pal: Dictionary, interactive: bool) -> void:
	var p: Player = game.player
	if p == null or p.held_fruit_id == "" or not held_menu_open:
		return
	var rect: Rect2 = _held_menu_rect()
	_card(rect, pal["card"] as Color, 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 8, Vector2(0.0, 4.0))
	_push_region("held_menu", rect)
	var fd: Dictionary = FruitData.fruit(p.held_fruit_id)
	var fname: String = String(fd.get("name", "Плод"))
	var rarity: String = String(fd.get("rarity", "common"))
	_label(Vector2(rect.position.x + 18.0, rect.position.y + 28.0), _fit_text("В сумке: %s" % fname, 15, rect.size.x - 130.0), 15, pal["text"] as Color)
	_label(Vector2(rect.end.x - 18.0, rect.position.y + 28.0), FruitData.rarity_name(rarity), 11, FruitData.rarity_color(rarity).darkened(0.28), HORIZONTAL_ALIGNMENT_RIGHT)
	var gap: float = 8.0
	var bw: float = (rect.size.x - 36.0 - gap * 2.0) / 3.0
	var by: float = rect.end.y - 54.0
	var bh: float = 38.0
	_btn(Rect2(rect.position.x + 18.0, by, bw, bh), "held_eat", "Съесть", "primary", pal, {}, 13)
	_btn(Rect2(rect.position.x + 18.0 + bw + gap, by, bw, bh), "held_drop", "Выбросить", "danger", pal, {}, 13)
	_btn(Rect2(rect.position.x + 18.0 + (bw + gap) * 2.0, by, bw, bh), "held_store", "В стор", "secondary", pal, {}, 13)


func _draw_dialogue_card(pal: Dictionary) -> void:
	var rect: Rect2 = _dialogue_card_rect()
	# Тёмная карточка #0A0B0E, скругление 22px, без stroke и стекла.
	_card(rect, pal["card"] as Color, 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 10, Vector2(0.0, 5.0))
	_push_region("dialogue_card", rect)
	var tx: float = rect.position.x + 20.0
	var name_txt: String = game.dialogue_name if game.dialogue_name != "" else "Житель острова"
	_label(Vector2(tx, rect.position.y + 30.0), _fit_text(name_txt, 18, rect.size.x - 40.0), 18, pal["text"] as Color)
	var role_txt: String = game.dialogue_role_name()
	var isl_txt: String = _island_name(game.dialogue_island)
	if isl_txt != "":
		role_txt = "%s · %s" % [role_txt, isl_txt]
	_label(Vector2(tx, rect.position.y + 48.0), _fit_text(role_txt, 12, rect.size.x - 40.0), 12, pal["azure"] as Color)
	# 1–2 живые реплики NPC.
	var live: Array[String] = game.dialogue_live_lines()
	var ly: float = rect.position.y + 68.0
	for li in range(mini(2, live.size())):
		_label(Vector2(tx, ly), _fit_text(live[li], 13, rect.size.x - 40.0), 13, pal["text"] as Color if li == 0 else pal["muted"] as Color)
		ly += 18.0
	# Прямые варианты ответа (без кнопок «Магазин»/«Квесты»).
	var opts: Array[Dictionary] = game.dialogue_options()
	var btns: Array[Dictionary] = []
	for oi in range(opts.size()):
		var od: Dictionary = opts[oi]
		btns.append({
			"id": "dlg_act",
			"label": String(od.get("label", "Ответить")),
			"style": "primary" if oi == 0 else "secondary",
			"meta": {"act": String(od.get("id", ""))}
		})
	btns.append({"id": "dialogue_leave", "label": "Уйти", "style": "danger", "meta": {}})
	var cols: int = 3
	var gap: float = 8.0
	var avail_w: float = rect.size.x - 40.0
	var bw: float = (avail_w - gap * float(cols - 1)) / float(cols)
	var bh: float = 38.0
	var rows: int = int(ceil(float(btns.size()) / float(cols)))
	var by0: float = rect.end.y - 12.0 - float(rows) * bh - float(rows - 1) * gap
	for i in range(btns.size()):
		var bd: Dictionary = btns[i]
		var col_i: int = i % cols
		var row_i: int = int(floor(float(i) / float(cols)))
		var br: Rect2 = Rect2(tx + float(col_i) * (bw + gap), by0 + float(row_i) * (bh + gap), bw, bh)
		_btn(br, String(bd["id"]), String(bd["label"]), String(bd["style"]), pal, bd.get("meta", {}) as Dictionary, 12)


func _draw_aim_overlay(pal: Dictionary) -> void:
	if game == null or game.player == null:
		return
	for key in pointers.keys():
		var pd: Dictionary = pointers[key] as Dictionary
		var sl: int = int(pd.get("skill", -1))
		if sl < 0:
			continue
		var anchor: Vector2 = _skill_slot_center(sl)
		var pos: Vector2 = pd.get("pos", anchor) as Vector2
		var info: Dictionary = game.player.get_active_skill_info(sl)
		var col: Color = info.get("color", pal["accent"] as Color) as Color
		var off: Vector2 = pos - anchor
		var dist: float = off.length()
		var canceled: bool = dist > 115.0
		var dirv: Vector2 = off / dist if dist > 0.5 else Vector2.ZERO
		# Кольцо-джойстик 52px (радиус 26) у кнопки способности.
		draw_circle(anchor, 27.0, Color(col.r, col.g, col.b, 0.16))
		draw_arc(anchor, 26.0, 0.0, TAU, 18, Color(col.r, col.g, col.b, 0.95), 3.0, false)
		var knob: Vector2 = anchor + dirv * minf(dist, 26.0)
		draw_circle(knob, 8.5, col.lightened(0.22))
		draw_arc(knob, 8.5, 0.0, TAU, 18, Color(1.0, 1.0, 1.0, 0.9), 2.0, false)
		if canceled:
			draw_circle(pos, 21.0, Color(0.72, 0.24, 0.24, 0.94))
			draw_line(pos + Vector2(-8.0, -8.0), pos + Vector2(8.0, 8.0), Color("#FFFFFF"), 3.4, false)
			draw_line(pos + Vector2(8.0, -8.0), pos + Vector2(-8.0, 8.0), Color("#FFFFFF"), 3.4, false)
			_label(Vector2(pos.x, pos.y - 28.0), "Отмена", 12, Color("#B63C3C"), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_buff_chips(pal: Dictionary, origin: Vector2) -> void:
	if game.player == null or not game.game_started:
		return
	var p: Player = game.player
	var x: float = origin.x
	var y: float = origin.y
	if p.aura_active:
		x = _draw_chip(pal, Vector2(x, y), "Аура ×1.2", Color("#B08CFF"))
	if p.instinct_active:
		x = _draw_chip(pal, Vector2(x, y), "Инстинкт", Color("#8CCBFF"))
	if p.is_flying():
		x = _draw_chip(pal, Vector2(x, y), "Полёт %.1f" % p.flight_timer, Color("#FFE680"))
	if p.in_boat and p.active_boat != null and is_instance_valid(p.active_boat):
		_draw_chip(pal, Vector2(x, y), "Лодка: %s" % p.active_boat.display_name, Color("#7DE2A8"))


func _draw_chip(pal: Dictionary, pos: Vector2, text: String, col: Color) -> float:
	var fs: int = 12
	var cw: float = _tw(text, fs) + 24.0
	var rect: Rect2 = Rect2(pos.x, pos.y, cw, 26.0)
	var bg: Color = pal["active"] as Color
	var fg: Color = pal["text"] as Color
	_card(rect, bg, 13, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 4, Vector2(0.0, 2.0))
	# Цветной маркер слева внутри пилюли.
	draw_circle(Vector2(rect.position.x + 12.0, rect.position.y + 13.0), 4.0, col)
	_label(Vector2(rect.position.x + 20.0, rect.position.y + 17.5), text, fs, fg)
	return pos.x + cw + 8.0


func _draw_menu_button(x: float, y: float, bw: float, bh: float, id: String, label: String, pal: Dictionary, interactive: bool, dot: bool, dot_color: Color) -> void:
	var rect: Rect2 = Rect2(x, y, bw, bh)
	var ps: float = _press_scale(id)
	_begin_scale(rect.get_center(), ps)
	var bg: Color = pal["card"] as Color
	_card(rect, bg, 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 4, Vector2(0.0, 2.0))
	_label_rect(rect, label, 14, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	if dot:
		draw_circle(Vector2(rect.end.x - 10.0, rect.position.y + 10.0), 4.5, dot_color)
	_end_scale()
	if interactive:
		_push_region(id, rect)


func _compass_info() -> Dictionary:
	if game == null or game.player == null:
		return {}
	var isl: Dictionary = game.compass_target_info()
	if isl.is_empty():
		return {}
	var target: Vector2 = isl.get("pos", Vector2.ZERO) as Vector2
	var to_t: Vector2 = target - game.player.global_position
	var dir: Vector2 = Vector2.ZERO
	if to_t.length() > 1.0:
		dir = to_t.normalized()
	return {
		"dir": dir,
		"dist": to_t.length(),
		"island_id": String(isl.get("id", "")),
		"name": String(isl.get("name", "")),
		"level_min": int(isl.get("level_min", 1)),
	}


func _draw_compass(pal: Dictionary) -> void:
	# Компактный компас в левой колонке; стрелка ведёт к острову по уровню героини.
	var center: Vector2 = Vector2(46.0, 58.0)
	var r: float = 31.0
	var card: Color = pal["card"] as Color
	var accent: Color = pal["accent"] as Color
	var muted: Color = pal["muted"] as Color
	var shadow: Color = pal["shadow"] as Color
	_card(Rect2(14.0, 12.0, 176.0, 108.0), card, 22, Color(0.0, 0.0, 0.0, 0.0), 0, shadow, 6, Vector2(0.0, 3.0))
	draw_circle(center + Vector2(0.0, 2.0), r, Color(shadow.r, shadow.g, shadow.b, shadow.a * 0.9))
	draw_circle(center, r, pal["nested"] as Color)
	draw_arc(center, r - 1.0, 0.0, TAU, 16, pal["active"] as Color, 3.4, false)
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		var len_i: float = 6.0 if i % 4 == 0 else 3.0
		draw_line(center + Vector2(cos(a), sin(a)) * (r - 4.0 - len_i), center + Vector2(cos(a), sin(a)) * (r - 4.0), muted, 1.4, false)
	var info: Dictionary = _compass_info()
	var dir: Vector2 = info.get("dir", Vector2.ZERO) as Vector2
	var tx: float = 86.0
	if game.game_started and dir != Vector2.ZERO:
		var tip: Vector2 = center + dir * 19.0
		var tail: Vector2 = center - dir * 13.0
		var side: Vector2 = dir.orthogonal() * 6.5
		draw_line(tip, center + side, accent, 4.2, false)
		draw_line(tip, center - side, accent, 4.2, false)
		draw_line(tail, center + side, muted, 3.2, false)
		draw_line(tail, center - side, muted, 3.2, false)
		draw_circle(center, 4.0, card)
		draw_arc(center, 4.0, 0.0, TAU, 14, accent, 1.8, false)
		var dist_m: int = int(round(float(info.get("dist", 0.0)) * 0.25))
		var island_name: String = _fit_text(String(info.get("name", "")), 12, 94.0)
		var lv_min: int = int(info.get("level_min", 1))
		_label(Vector2(tx, center.y - 14.0), "Компас · Lv.%d+" % lv_min, 10, muted)
		_label(Vector2(tx, center.y + 3.0), island_name, 12, pal["text"] as Color)
		_label(Vector2(tx, center.y + 21.0), "%d м" % dist_m, 11, accent)
	else:
		_label(Vector2(tx, center.y - 8.0), "Компас", 11, muted)
		_label(Vector2(tx, center.y + 12.0), "Первое море", 12, pal["text"] as Color)
	if game.active_quest_id != "":
		draw_circle(center + Vector2(-22.0, -22.0), 5.0, Color("#C98A12"))
		draw_circle(center + Vector2(-22.0, -22.0), 2.0, Color("#FFF1B8"))


func _draw_joystick(pal: Dictionary, _interactive: bool) -> void:
	var base: Vector2 = _joy_base()
	var active: bool = joy_pointer != -1
	var card: Color = pal["card"] as Color
	var shadow: Color = pal["shadow"] as Color
	var accent: Color = pal["accent"] as Color
	var base_col: Color = (pal["active"] as Color).lerp(card, 0.35 if active else 0.65)
	draw_circle(base + Vector2(0.0, 4.0), 74.0, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.1))
	draw_circle(base, 74.0, base_col)
	draw_arc(base, 70.0, 0.0, TAU, 16, (pal["wave"] as Color).lerp(card, 0.25), 4.0, false)
	draw_arc(base, 34.0, 0.0, TAU, 14, (pal["wave"] as Color).lerp(card, 0.4), 2.0, false)
	for i in range(4):
		var a: float = TAU * float(i) / 4.0
		draw_line(base + Vector2(cos(a), sin(a)) * 46.0, base + Vector2(cos(a), sin(a)) * 58.0, pal["wave"] as Color, 2.6, false)
	var knob: Vector2 = base + joy_knob
	draw_circle(knob + Vector2(0.0, 3.0), 31.0, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.3))
	draw_circle(knob, 31.0, card)
	draw_arc(knob, 27.0, 0.0, TAU, 14, accent, 4.0, false)
	draw_circle(knob, 8.0, accent)
	if joy_vector.length() > 0.05:
		draw_line(knob, knob + joy_vector * 18.0, accent, 2.5, false)


func _draw_action_button(cx: float, cy: float, radius: float, id: String, kind: String, caption: String, pal: Dictionary, interactive: bool, highlight: bool = false) -> void:
	var center: Vector2 = Vector2(cx, cy)
	var ps: float = _press_scale(id)
	_begin_scale(center, ps)
	var shadow: Color = pal["shadow"] as Color
	var card: Color = pal["card"] as Color
	var accent: Color = pal["accent"] as Color
	var active: Color = pal["active"] as Color
	draw_circle(center + Vector2(0.0, 5.0), radius, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.15))
	var bg: Color = card
	var ring_col: Color = active
	var fg: Color = pal["text"] as Color
	if highlight:
		bg = accent
		ring_col = accent
		fg = pal["on_accent"] as Color
	draw_circle(center, radius, bg)
	draw_arc(center, radius - 1.5, 0.0, TAU, 18, ring_col, 4.0, false)
	match kind:
		"attack":
			var blade_a: Vector2 = center + Vector2(-21.0, 21.0)
			var blade_b: Vector2 = center + Vector2(20.0, -20.0)
			draw_line(blade_a, blade_b, fg, 6.0, false)
			draw_line(blade_a, center + Vector2(-28.0, 28.0), fg, 4.0, false)
			draw_line(center + Vector2(-12.0, -4.0), center + Vector2(4.0, 12.0), fg, 4.5, false)
			draw_arc(center, radius - 12.0, -1.25, 0.1, 16, accent if not highlight else fg, 2.6, false)
		"jump":
			draw_line(center + Vector2(0.0, 15.0), center + Vector2(0.0, -17.0), fg, 5.0, false)
			draw_polyline(PackedVector2Array([center + Vector2(-12.0, -5.0), center + Vector2(0.0, -18.0), center + Vector2(12.0, -5.0)]), fg, 5.0, false)
			draw_arc(center + Vector2(0.0, 20.0), 12.0, 0.2 * PI, 0.8 * PI, 10, fg, 3.0, false)
		"dash":
			draw_polyline(PackedVector2Array([center + Vector2(-16.0, -13.0), center + Vector2(-2.0, 0.0), center + Vector2(-16.0, 13.0)]), fg, 5.0, false)
			draw_polyline(PackedVector2Array([center + Vector2(2.0, -13.0), center + Vector2(16.0, 0.0), center + Vector2(2.0, 13.0)]), fg, 5.0, false)
		"interact":
			var key_rect: Rect2 = Rect2(center.x - 15.0, center.y - 15.0, 30.0, 30.0)
			_card(key_rect, Color(0.0, 0.0, 0.0, 0.0), 8, fg, 3)
			_label(Vector2(center.x, center.y + 7.0), "E", 18, fg, HORIZONTAL_ALIGNMENT_CENTER)
		_:
			pass
	var cap_col: Color = pal["text"] as Color
	cap_col.a = 0.94
	if highlight:
		cap_col = accent
	_label(Vector2(cx, cy + radius + 17.0), caption, 12, cap_col, HORIZONTAL_ALIGNMENT_CENTER)
	_end_scale()
	if interactive:
		_push_region(id, Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)))


func _draw_skill_button(cx: float, cy: float, slot: int, key_label: String, pal: Dictionary, interactive: bool) -> void:
	var id: String = "skill_%d" % slot
	var center: Vector2 = Vector2(cx, cy)
	var radius: float = 34.0
	var p: Player = game.player
	var info: Dictionary = p.get_active_skill_info(slot) if p != null else {}
	if info.is_empty():
		# Нет реального навыка в этом слоте — кнопка не рисуется вовсе (без прочерков и пустых кружков).
		return
	var ps: float = _press_scale(id)
	_begin_scale(center, ps)
	var shadow: Color = pal["shadow"] as Color
	var card: Color = pal["card"] as Color
	var active: Color = pal["active"] as Color
	var muted: Color = pal["muted"] as Color
	draw_circle(center + Vector2(0.0, 4.0), radius, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.1))
	var border: Color = info.get("color", active) as Color
	var fg: Color = pal["text"] as Color
	var locked: bool = bool(info.get("locked", false))
	var skill_name: String = String(info.get("name", "Навык"))
	var cd: float = float(info.get("cd", 0.0))
	var cd_max: float = maxf(0.01, float(info.get("cd_max", 1.0)))
	draw_circle(center, radius, card)
	draw_arc(center, radius - 1.5, 0.0, TAU, 18, border, 4.0, false)
	if locked:
		# замок
		var lc: Color = muted
		draw_arc(center + Vector2(0.0, -3.0), 6.5, PI, TAU, 12, lc, 2.6, false)
		_card(Rect2(center.x - 9.0, center.y - 3.0, 18.0, 14.0), lc, 8)
		draw_circle(center + Vector2(0.0, 4.0), 2.2, card)
	else:
		var lines: Array[String] = _split_two_lines(skill_name, 11, radius * 1.62)
		if lines.size() == 1:
			_label(Vector2(center.x, center.y + 4.0), _fit_text(lines[0], 11, radius * 1.62), 11, fg, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_label(Vector2(center.x, center.y - 2.0), _fit_text(lines[0], 11, radius * 1.62), 11, fg, HORIZONTAL_ALIGNMENT_CENTER)
			_label(Vector2(center.x, center.y + 11.0), _fit_text(lines[1], 11, radius * 1.62), 11, fg, HORIZONTAL_ALIGNMENT_CENTER)
		if cd > 0.0:
			var ratio: float = clampf(cd / cd_max, 0.0, 1.0)
			var steps: int = 24
			if _cd_pts.size() != steps + 2:
				_cd_pts.resize(steps + 2)
			_cd_pts[0] = center
			var start_a: float = -PI * 0.5
			for i in range(steps + 1):
				var a: float = start_a + TAU * ratio * float(i) / float(steps)
				_cd_pts[i + 1] = center + Vector2(cos(a), sin(a)) * (radius - 3.0)
			draw_colored_polygon(_cd_pts, Color(0.0, 0.0, 0.0, 0.48))
			_label(Vector2(center.x, center.y + 5.0), "%.1f" % cd, 13, Color(1.0, 1.0, 1.0, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	# Стоимость энергии (дракон): жёлтая при достатке, красная при нехватке.
	var e_cost: float = float(info.get("energy", 0.0))
	if not locked and e_cost > 0.0:
		var no_en: bool = bool(info.get("no_energy", false))
		var cost_col: Color = Color("#FF5A4E") if no_en else Color("#FFE066")
		_card(Rect2(center.x - 14.0, center.y + radius - 17.0, 28.0, 13.0), Color("#0A0B0E"), 6)
		_label(Vector2(center.x, center.y + radius - 7.0), str(int(round(e_cost))), 9, cost_col, HORIZONTAL_ALIGNMENT_CENTER)
	# Бейдж клавиши
	var badge: Vector2 = center + Vector2(-radius * 0.72, -radius * 0.72)
	draw_circle(badge, 11.5, active)
	_label(Vector2(badge.x, badge.y + 4.0), key_label, 11, pal["on_active"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	_end_scale()
	if interactive:
		_push_region(id, Rect2(center - Vector2(radius + 4.0, radius + 4.0), Vector2((radius + 4.0) * 2.0, (radius + 4.0) * 2.0)))


func _draw_hint(pal: Dictionary, text: String, center: Vector2) -> void:
	var fs: int = 13
	var tw: float = _tw(text, fs)
	var bw: float = clampf(tw + 36.0, 220.0, 340.0)
	var max_x: float = maxf(12.0, size.x - 12.0 - bw)
	var hx: float = clampf(center.x - bw * 0.5, 12.0, max_x)
	var rect: Rect2 = Rect2(hx, center.y - 17.0, bw, 34.0)
	_card(rect, pal["card"] as Color, 17, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 6, Vector2(0.0, 3.0))
	_label_rect(rect, _fit_text(text, fs, bw - 24.0), fs, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Модальные окна: каркас и общие элементы
# ---------------------------------------------------------------------------

func _panel_for(kind: String) -> Rect2:
	var sw: float = size.x
	var sh: float = size.y
	var want_w: float = 760.0
	var want_h: float = 560.0
	match kind:
		"stats":
			want_w = 580.0
			want_h = 470.0
		"inventory":
			want_w = 1180.0
			want_h = 660.0
		"character":
			want_w = 800.0
			want_h = 580.0
		"fruits":
			want_w = 880.0
			want_h = 600.0
		"techniques", "teacher":
			want_w = 840.0
			want_h = 540.0
		"boat_shop":
			want_w = 880.0
			want_h = 560.0
		"spinner":
			want_w = 840.0
			want_h = 580.0
		"portal":
			want_w = 920.0
			want_h = 680.0
		"weapon":
			want_w = 760.0
			want_h = 500.0
		"fruit_shop":
			want_w = 920.0
			want_h = 620.0
		"sword_dealer":
			want_w = 900.0
			want_h = 600.0
		"quest":
			want_w = 860.0
			want_h = 640.0
		"settings":
			want_w = 820.0
			want_h = 620.0
		_:
			pass
	var pw: float = minf(want_w, sw - 24.0)
	var ph: float = minf(want_h, sh - 24.0)
	return Rect2((sw - pw) * 0.5, (sh - ph) * 0.5, pw, ph)


func _draw_modal_layer(pal: Dictionary) -> void:
	var overlay: Color = pal["overlay"] as Color
	draw_rect(Rect2(Vector2.ZERO, size), overlay)
	var panel: Rect2 = _panel_for(modal_kind)
	_base_center = panel.get_center()
	_base_scale = 1.0
	_apply_base_tf()
	var shadow: Color = pal["shadow"] as Color
	var sh_a: float = minf(0.6, shadow.a * 1.7)
	var panel_bg: Color = pal["card"] as Color
	draw_style_box(_sb_flat(panel_bg, 22, Color(0.0, 0.0, 0.0, 0.0), 0, Color(shadow.r, shadow.g, shadow.b, sh_a), 18, Vector2(0.0, 8.0)), panel)
	match modal_kind:
		"settings":
			_modal_settings(panel, pal)
		"stats":
			_modal_stats(panel, pal)
		"inventory":
			_modal_inventory(panel, pal)
		"character":
			_modal_character(panel, pal)
		"fruits":
			_modal_fruits(panel, pal)
		"techniques", "teacher":
			_modal_techniques(panel, pal)
		"boat_shop":
			_modal_boat_shop(panel, pal)
		"spinner":
			_modal_spinner(panel, pal)
		"portal":
			_modal_portal(panel, pal)
		"weapon":
			_modal_weapon(panel, pal)
		"fruit_shop":
			_modal_fruit_shop(panel, pal)
		"sword_dealer":
			_modal_sword_dealer(panel, pal)
		"quest":
			_modal_quest(panel, pal)
		_:
			_modal_quest(panel, pal)
	_end_scale()


func _modal_header(panel: Rect2, title: String, subtitle: String, pal: Dictionary, closable: bool = true) -> void:
	_label(Vector2(panel.position.x + 28.0, panel.position.y + 42.0), title, 22, pal["text"] as Color)
	if subtitle != "":
		_label(Vector2(panel.position.x + 28.0, panel.position.y + 64.0), _fit_text(subtitle, 13, panel.size.x - 140.0), 13, pal["muted"] as Color)
	if closable:
		var cr: Rect2 = Rect2(panel.end.x - 60.0, panel.position.y + 18.0, 44.0, 44.0)
		var ps: float = _press_scale("close_modal")
		_begin_scale(cr.get_center(), ps)
		_card(cr, pal["active"] as Color, 22)
		var c: Vector2 = cr.get_center()
		var fg: Color = pal["text"] as Color
		draw_line(c + Vector2(-8.0, -8.0), c + Vector2(8.0, 8.0), fg, 3.0, false)
		draw_line(c + Vector2(8.0, -8.0), c + Vector2(-8.0, 8.0), fg, 3.0, false)
		_end_scale()
		_push_region("close_modal", cr)


func _btn(rect: Rect2, id: String, label: String, style: String, pal: Dictionary, meta: Dictionary = {}, fs: int = 15, register: bool = true) -> void:
	var ps: float = _press_scale(id)
	_begin_scale(rect.get_center(), ps)
	var bg: Color = pal["accent"] as Color
	var fg: Color = pal["on_accent"] as Color
	match style:
		"primary":
			bg = pal["accent"] as Color
			fg = pal["on_accent"] as Color
		"secondary":
			bg = pal["active"] as Color
			fg = pal["on_active"] as Color
		"gold":
			bg = Color("#F2A93B")
			fg = Color("#3A2500")
		"danger":
			bg = Color("#2A171A")
			fg = pal["danger"] as Color
		"disabled":
			bg = pal["active"] as Color
			fg = pal["muted"] as Color
		_:
			bg = pal["card"] as Color
			fg = pal["text"] as Color
	var radius: int = 22 if rect.size.y >= 42.0 else 8
	_card(rect, bg, radius, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 4, Vector2(0.0, 2.0))
	var use_fs: int = fs
	var tw: float = _tw(label, use_fs)
	var max_w: float = rect.size.x - 18.0
	while use_fs > 10 and tw > max_w:
		use_fs -= 1
		tw = _tw(label, use_fs)
	_label_rect(rect, label, use_fs, fg, HORIZONTAL_ALIGNMENT_CENTER)
	_end_scale()
	if register:
		_push_region(id, rect, meta)


func _island_name(island_id: String) -> String:
	if island_id == "":
		return "Первое море"
	var isl: Dictionary = WorldData.island_by_id(island_id)
	if isl.is_empty():
		return "Первое море"
	return String(isl.get("name", ""))


func _quests_done_total() -> int:
	if game == null:
		return 0
	return game.completed_quests.size()


func _island_quests_done(island_id: String) -> bool:
	if game == null or island_id == "":
		return false
	for key in game.completed_quests:
		var ks: String = String(key)
		if ks == island_id or ks.begins_with(island_id + ":"):
			return true
	return false


func _draw_tech_icon(ic: Vector2, key: String, col: Color) -> void:
	if key == "aura":
		draw_arc(ic, 16.0, 0.0, TAU, 18, col, 3.0, false)
		draw_arc(ic, 9.0, 0.0, TAU, 18, col, 2.4, false)
		draw_circle(ic, 3.5, col)
		for i in range(4):
			var a: float = TAU * float(i) / 4.0 + 0.4
			draw_line(ic + Vector2(cos(a), sin(a)) * 19.0, ic + Vector2(cos(a), sin(a)) * 24.0, col, 2.4, false)
	elif key == "instinct":
		_ellipse(ic, 17.0, 10.0, col, 20)
		draw_circle(ic, 6.0, Color(0.0, 0.0, 0.0, 0.4))
		draw_circle(ic, 2.6, col)
	else:
		draw_polyline(PackedVector2Array([ic + Vector2(-10.0, 2.0), ic + Vector2(0.0, -9.0), ic + Vector2(10.0, 2.0)]), col, 3.4, false)
		draw_polyline(PackedVector2Array([ic + Vector2(-10.0, 12.0), ic + Vector2(0.0, 1.0), ic + Vector2(10.0, 12.0)]), col, 3.4, false)


func _draw_boat_emblem(center: Vector2, tid: String, col: Color, sc: float) -> void:
	var white: Color = Color(1.0, 1.0, 1.0, 0.95)
	draw_arc(center + Vector2(0.0, 22.0) * sc, 34.0 * sc, 0.15 * PI, 0.85 * PI, 16, Color(col.r, col.g, col.b, 0.55), 3.0 * sc, false)
	var hull: PackedVector2Array = PackedVector2Array([
		center + Vector2(-36.0, 4.0) * sc, center + Vector2(36.0, 4.0) * sc,
		center + Vector2(24.0, 22.0) * sc, center + Vector2(-26.0, 22.0) * sc
	])
	draw_colored_polygon(hull, col)
	draw_polyline(PackedVector2Array([hull[0], hull[3], hull[2], hull[1], hull[0]]), col.lightened(0.3), 2.5 * sc, false)
	if tid == "speed":
		draw_rect(Rect2(center + Vector2(-13.0, -9.0) * sc, Vector2(27.0, 13.0) * sc), white)
		draw_rect(Rect2(center + Vector2(19.0, -3.0) * sc, Vector2(9.0, 7.0) * sc), col.darkened(0.3))
		draw_arc(center + Vector2(-38.0, 14.0) * sc, 10.0 * sc, 0.55 * PI, 1.45 * PI, 8, Color(col.r, col.g, col.b, 0.7), 3.0 * sc, false)
	else:
		draw_line(center + Vector2(0.0, 4.0) * sc, center + Vector2(0.0, -40.0) * sc, white, 3.0 * sc, false)
		var sail: PackedVector2Array = PackedVector2Array([
			center + Vector2(3.0, -38.0) * sc, center + Vector2(31.0, 0.0) * sc, center + Vector2(3.0, 0.0) * sc
		])
		draw_colored_polygon(sail, white)
		if tid == "sloop":
			var sail2: PackedVector2Array = PackedVector2Array([
				center + Vector2(-3.0, -30.0) * sc, center + Vector2(-25.0, 0.0) * sc, center + Vector2(-3.0, 0.0) * sc
			])
			draw_colored_polygon(sail2, Color(1.0, 1.0, 1.0, 0.8))


# ---------------------------------------------------------------------------
# Стартовый экран: выбор героини (две карточки с фото) + логотип
# ---------------------------------------------------------------------------

func _draw_logo(center: Vector2, s: float) -> void:
	if not _logo_checked:
		_logo_checked = true
		if ResourceLoader.exists("res://assets/logo.png"):
			_logo_tex = load("res://assets/logo.png") as Texture2D
	if _logo_tex != null:
		draw_texture_rect(_logo_tex, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false)
		return
	# Процедурная эмблема Sable Fruits: тёмный squircle, лазурные волны и тёмный плод.
	var rect: Rect2 = Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s))
	_card(rect, Color("#14161C"), 22, Color(0.0, 0.0, 0.0, 0.0), 0, Color(0.0, 0.0, 0.0, 0.42), 8, Vector2(0.0, 4.0))
	draw_circle(center + Vector2(0.0, -s * 0.03), s * 0.27, Color("#0A0B0E"))
	draw_arc(center + Vector2(0.0, -s * 0.03), s * 0.27, 0.0, TAU, 18, Color("#F5F7FA"), maxf(2.0, s * 0.035), false)
	draw_circle(center + Vector2(-s * 0.08, -s * 0.10), s * 0.07, Color("#F5F7FA"))
	draw_line(center + Vector2(s * 0.02, -s * 0.28), center + Vector2(s * 0.16, -s * 0.38), Color("#7CE8FF"), maxf(2.0, s * 0.05), false)
	_ellipse(center + Vector2(s * 0.20, -s * 0.37), s * 0.11, s * 0.05, Color("#7CE8FF"), 12)
	draw_arc(center + Vector2(0.0, s * 0.16), s * 0.32, 0.25, PI - 0.25, 16, Color("#7CE8FF"), maxf(2.0, s * 0.045), false)
	draw_arc(center + Vector2(0.0, s * 0.24), s * 0.38, 0.38, PI - 0.38, 16, Color("#F5F7FA"), maxf(1.5, s * 0.03), false)
	if s >= 120.0:
		_label(Vector2(center.x, rect.end.y - s * 0.12), "Sable Fruits", int(clampf(s * 0.11, 14.0, 38.0)), Color("#F5F7FA"), HORIZONTAL_ALIGNMENT_CENTER)


func _hero_portrait_tex(hero_id: String) -> Texture2D:
	var key: String = "akari" if hero_id == "akari" else "izumi"
	if _hero_tex_cache.has(key):
		return _hero_tex_cache[key] as Texture2D
	var tex: Texture2D = null
	var path: String = "res://assets/hero_%s.png" % key
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_hero_tex_cache[key] = tex
	return tex


## Рисует вырезанную фотографию героини, вписанную в area.
## Возвращает false, если текстура ещё не загружена.
func _draw_hero_portrait(area: Rect2, hero_id: String, t: float, bob_amp: float = 2.0) -> bool:
	var tex: Texture2D = _hero_portrait_tex(hero_id)
	if tex == null:
		return false
	var ts: Vector2 = tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		return false
	var sc: float = minf(area.size.x / ts.x, area.size.y / ts.y)
	var ds: Vector2 = ts * sc
	var bob: float = sin(t * 1.8) * bob_amp
	var pos: Vector2 = Vector2(area.get_center().x - ds.x * 0.5, area.get_center().y - ds.y * 0.5 + bob)
	draw_texture_rect(tex, Rect2(pos, ds), false)
	return true


# ---------------------------------------------------------------------------
# Модалка: персонаж
# ---------------------------------------------------------------------------

func _modal_stats(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var sub: String = "Lv.%d · Монеты: %s" % [p.level, _fmt(p.coins)]
	_modal_header(panel, "Статы", sub, pal, true)
	var top: float = panel.position.y + 86.0
	var row_defs: Array[Dictionary] = [
		{"key": "melee", "name": "Ближний бой", "desc": "Урон меча и ударов"},
		{"key": "defense", "name": "Защита", "desc": "Здоровье и снижение урона"},
		{"key": "sword", "name": "Меч", "desc": "Скорость и сила комбо"},
		{"key": "fruit", "name": "Плод", "desc": "Урон навыков плода"}
	]
	var row_h: float = 64.0
	var row_gap: float = 8.0
	var row_w: float = panel.size.x - 56.0
	var ry: float = top
	for rd in row_defs:
		var rr: Rect2 = Rect2(panel.position.x + 28.0, ry, row_w, row_h)
		_card(rr, pal["nested"] as Color, 8, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 4, Vector2(0.0, 2.0))
		var key: String = String(rd["key"])
		var val: int = int(p.stats.get(key, 1))
		_label(Vector2(rr.position.x + 18.0, rr.position.y + 27.0), String(rd["name"]), 16, pal["text"] as Color)
		_label(Vector2(rr.position.x + 18.0, rr.position.y + 46.0), String(rd["desc"]), 11, pal["muted"] as Color)
		_label(Vector2(rr.end.x - 122.0, rr.position.y + 40.0), "%d" % val, 22, pal["accent"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		var plus_rect: Rect2 = Rect2(rr.end.x - 62.0, rr.position.y + 12.0, 46.0, 40.0)
		_btn(plus_rect, "stat_" + key, "+", "gold" if p.stat_points > 0 else "disabled", pal, {}, 20)
		ry += row_h + row_gap
	var pts_col: Color = pal["azure"] as Color if p.stat_points > 0 else pal["muted"] as Color
	_label(Vector2(panel.position.x + 30.0, ry + 24.0), "Свободные очки: %d" % p.stat_points, 15, pts_col)
	_label(Vector2(panel.position.x + 30.0, ry + 46.0), "Здоровье: %d / %d" % [int(ceil(p.hp)), int(round(p.max_hp))], 12, pal["muted"] as Color)
	var reset_rect: Rect2 = Rect2(panel.end.x - 62.0 - 156.0, ry + 8.0, 156.0, 44.0)
	_btn(reset_rect, "stats_reset", "Сброс", "secondary", pal, {}, 15)


func _style_desc(style_id: String) -> String:
	match style_id:
		"fight":
			return "Ближний бой без оружия: быстрые серии и комбо-удар."
		"sword":
			return "Бой экипированным мечом: навыки Z/X зависят от клинка."
		"fruit":
			return "Съеденный плод: три навыка Z/X/C с мастерством."
		_:
			return ""


func _inv_collect(p: Player, tab: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if p == null:
		return out
	if tab == "backpack":
		for sid in p.owned_swords:
			var sd: Dictionary = SwordData.sword(sid)
			if sd.is_empty():
				continue
			out.append({
				"key": "sword:" + sid, "kind": "sword", "id": sid,
				"name": String(sd.get("name", "Меч")), "rarity": String(sd.get("rarity", "common")),
				"where": "", "index": -1, "badge": ""
			})
	elif tab == "fruits":
		if p.eaten_fruit_id != "":
			var fd_e: Dictionary = FruitData.fruit(p.eaten_fruit_id)
			if not fd_e.is_empty():
				out.append({
					"key": "eaten:" + p.eaten_fruit_id, "kind": "fruit", "id": p.eaten_fruit_id,
					"name": String(fd_e.get("name", "Плод")), "rarity": String(fd_e.get("rarity", "common")),
					"where": "eaten", "index": -1, "badge": "СЪЕДЕН"
				})
		if p.held_fruit_id != "":
			var fd_h: Dictionary = FruitData.fruit(p.held_fruit_id)
			if not fd_h.is_empty():
				out.append({
					"key": "held:" + p.held_fruit_id, "kind": "fruit", "id": p.held_fruit_id,
					"name": String(fd_h.get("name", "Плод")), "rarity": String(fd_h.get("rarity", "common")),
					"where": "held", "index": -1, "badge": "В СУМКЕ"
				})
	elif tab == "stash":
		# Тайник — только физические плоды, положенные игроком в fruit_storage.
		for i in range(p.fruit_inventory.size()):
			var fid: String = p.fruit_inventory[i]
			var fd: Dictionary = FruitData.fruit(fid)
			if fd.is_empty():
				continue
			out.append({
				"key": "stash:%d:%s" % [i, fid], "kind": "fruit", "id": fid,
				"name": String(fd.get("name", "Плод")), "rarity": String(fd.get("rarity", "common")),
				"where": "stash", "index": i, "badge": ""
			})
	return out


func _inv_rarity_rank(rarity: String) -> int:
	match rarity:
		"mythic":
			return 5
		"legendary":
			return 4
		"epic":
			return 3
		"rare":
			return 2
		"uncommon":
			return 1
		_:
			return 0


func _inv_query_items(p: Player, tab: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all_items: Array[Dictionary] = _inv_collect(p, tab)
	var q: String = inv_search.strip_edges().to_lower()
	for it in all_items:
		if q != "":
			var nm: String = String(it["name"]).to_lower()
			if nm.find(q) < 0 and String(it["id"]).to_lower().find(q) < 0:
				continue
		out.append(it)
	return out


func _inv_items(p: Player) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var query_items: Array[Dictionary] = _inv_query_items(p, inv_tab)
	for it in query_items:
		if inv_filter != "all" and String(it["rarity"]) != inv_filter:
			continue
		out.append(it)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = _inv_rarity_rank(String(a["rarity"]))
		var rb: int = _inv_rarity_rank(String(b["rarity"]))
		if ra != rb:
			return ra > rb
		return String(a["name"]) < String(b["name"])
	)
	return out


func _inv_page_count(p: Player) -> int:
	var n: int = _inv_items(p).size()
	return maxi(1, int(ceil(float(n) / float(INV_PAGE_SIZE))))


func _inv_filter_options(p: Player) -> Array[Dictionary]:
	var query_items: Array[Dictionary] = _inv_query_items(p, inv_tab)
	var counts: Dictionary = {}
	for it in query_items:
		var r: String = String(it.get("rarity", "common"))
		counts[r] = int(counts.get(r, 0)) + 1
	var defs: Array[Dictionary] = []
	if inv_tab == "backpack":
		defs = [
			{"id": "all", "n": "Все"},
			{"id": "common", "n": "Обычные"},
			{"id": "uncommon", "n": "Необычные"},
			{"id": "rare", "n": "Редкие"},
			{"id": "epic", "n": "Эпические"},
			{"id": "legendary", "n": "Легендарные"},
			{"id": "mythic", "n": "Мифические"}
		]
	else:
		defs = [
			{"id": "all", "n": "Все"},
			{"id": "common", "n": "Обычные"},
			{"id": "uncommon", "n": "Необычные"},
			{"id": "rare", "n": "Редкие"},
			{"id": "legendary", "n": "Легендарные"}
		]
	var out: Array[Dictionary] = []
	for d in defs:
		var did: String = String(d["id"])
		var cnt: int = query_items.size() if did == "all" else int(counts.get(did, 0))
		out.append({"id": did, "label": "%s (%d)" % [String(d["n"]), cnt], "count": cnt})
	return out


func _inv_find_item(p: Player, key: String) -> Dictionary:
	if key == "":
		return {}
	var all_items: Array[Dictionary] = _inv_collect(p, inv_tab)
	for it in all_items:
		if String(it["key"]) == key:
			return it
	return {}


func _inv_card_rect(area: Rect2, idx: int, total: int, gap: float) -> Rect2:
	if total <= 0:
		return Rect2(area.position, Vector2.ZERO)
	var max_cols: int = 3 if area.size.x >= 560.0 else 2
	var cols: int = mini(max_cols, total)
	var rows: int = int(ceil(float(total) / float(cols)))
	var cw: float = (area.size.x - gap * float(cols - 1)) / float(cols)
	cw = minf(cw, 366.0)
	var ch: float = minf((area.size.y - gap * float(rows - 1)) / float(rows), cw * 0.94)
	ch = clampf(ch, 120.0, 296.0)
	var used_w: float = cw * float(cols) + gap * float(cols - 1)
	var used_h: float = ch * float(rows) + gap * float(rows - 1)
	var x0: float = area.position.x + (area.size.x - used_w) * 0.5
	var y0: float = area.position.y + (area.size.y - used_h) * 0.5
	var col: int = idx % cols
	var row: int = int(float(idx) / float(cols))
	return Rect2(x0 + float(col) * (cw + gap), y0 + float(row) * (ch + gap), cw, ch)


func _draw_inv_tab_icon(center: Vector2, tab_id: String, active: bool, pal: Dictionary) -> void:
	var a: float = 1.0 if active else 0.72
	if tab_id == "backpack":
		var blade_a: Color = Color("#E8F4FF")
		blade_a.a = a
		var blade_b: Color = Color("#7CE8FF")
		blade_b.a = a
		var gold_c: Color = Color("#F2C14E")
		gold_c.a = a
		var grip_c: Color = Color("#9AA3B2")
		grip_c.a = a
		# Скрещённые клинки: лезвия, гарды и рукояти.
		draw_line(center + Vector2(-14.0, 13.0), center + Vector2(14.0, -19.0), blade_a, 4.4, true)
		draw_line(center + Vector2(14.0, 13.0), center + Vector2(-14.0, -19.0), blade_b, 4.4, true)
		draw_line(center + Vector2(-20.0, 7.0), center + Vector2(-7.0, 19.0), gold_c, 4.0, true)
		draw_line(center + Vector2(20.0, 7.0), center + Vector2(7.0, 19.0), gold_c, 4.0, true)
		draw_line(center + Vector2(-13.0, 15.0), center + Vector2(-20.0, 22.0), grip_c, 4.0, true)
		draw_line(center + Vector2(13.0, 15.0), center + Vector2(20.0, 22.0), grip_c, 4.0, true)
	elif tab_id == "fruits":
		var body: Color = Color("#FF8A3D")
		body.a = a
		var body_hi: Color = Color(1.0, 1.0, 1.0, 0.26 * a)
		var leaf: Color = Color("#43B581")
		leaf.a = a
		var stem: Color = Color("#8B5A2B")
		stem.a = a
		draw_line(center + Vector2(0.0, -12.0), center + Vector2(4.0, -22.0), stem, 3.4, true)
		_ellipse(center + Vector2(11.0, -17.0), 9.0, 4.6, leaf, 12)
		draw_circle(center + Vector2(0.0, 4.0), 17.0, body)
		draw_circle(center + Vector2(-5.5, -2.0), 5.4, body_hi)
		draw_arc(center + Vector2(0.0, 4.0), 17.0, 0.15, 1.2, 10, Color(0.0, 0.0, 0.0, 0.22 * a), 2.4, false)
	else:
		var wood: Color = Color("#F2A93B")
		wood.a = a
		var wood_top: Color = Color("#FFC866")
		wood_top.a = a
		var dark: Color = Color("#7A4A16")
		dark.a = a
		_card(Rect2(center.x - 19.0, center.y - 2.0, 38.0, 21.0), wood, 6)
		_card(Rect2(center.x - 21.0, center.y - 12.0, 42.0, 12.0), wood_top, 6)
		_card(Rect2(center.x - 5.0, center.y - 4.0, 10.0, 11.0), dark, 3)
		draw_circle(center + Vector2(0.0, 1.0), 1.8, Color(1.0, 1.0, 1.0, 0.75 * a))


func _inv_draw_card(crd: Rect2, pal: Dictionary, p: Player, it: Dictionary, dup_count: int) -> void:
	var key_i: String = String(it["key"])
	var kind_i: String = String(it["kind"])
	var id_i: String = String(it["id"])
	var rarity_i: String = String(it["rarity"])
	var selected_i: bool = inv_sel == key_i
	var rcol: Color = SwordData.rarity_color(rarity_i) if kind_i == "sword" else FruitData.rarity_color(rarity_i)
	var rname: String = SwordData.rarity_name(rarity_i) if kind_i == "sword" else FruitData.rarity_name(rarity_i)
	var nested: Color = pal["nested"] as Color
	var text_col: Color = pal["text"] as Color
	var ps: float = _press_scale("inv_pick_" + key_i)
	_begin_scale(crd.get_center(), ps)
	# Матовая карточка, тонированная цветом редкости; выбранная — ярче.
	var bg_i: Color = nested.lerp(rcol, 0.50 if selected_i else 0.25)
	_card(crd, bg_i, 16, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 6, Vector2(0.0, 3.0))
	# Крупная процедурная иконка предмета.
	var ico_sz: float = clampf(minf(crd.size.x * 0.46, crd.size.y * 0.50), 56.0, 150.0)
	var ico_c: Vector2 = Vector2(crd.get_center().x, crd.position.y + crd.size.y * 0.42)
	if kind_i == "sword":
		SwordVisuals.draw_sword_icon(self, id_i, ico_c, ico_sz, _now_t())
	else:
		FruitVisuals.draw_fruit_icon(self, id_i, ico_c, ico_sz * 0.92, _now_t())
	# Бейдж редкости сверху слева.
	var badge_fs: int = 10 if crd.size.x < 250.0 else 11
	var rbw: float = _tw(rname, badge_fs) + 16.0
	var rb: Rect2 = Rect2(crd.position.x + 10.0, crd.position.y + 10.0, rbw, 22.0)
	_card(rb, Color(0.03, 0.04, 0.07, 0.52), 8)
	_label_rect(rb, rname, badge_fs, rcol.lightened(0.28), HORIZONTAL_ALIGNMENT_CENTER)
	# Статус-бейдж сверху справа (экипирован / в сумке / съеден).
	var status_txt: String = ""
	if kind_i == "sword":
		if p.equipped_sword == id_i:
			status_txt = "В РУКАХ"
	else:
		status_txt = String(it.get("badge", ""))
	if status_txt != "":
		var sf: int = 10
		var sbw: float = minf(_tw(status_txt, sf) + 16.0, crd.size.x * 0.50)
		var sbr: Rect2 = Rect2(crd.end.x - 10.0 - sbw, crd.position.y + 10.0, sbw, 22.0)
		_card(sbr, text_col, 8)
		_label_rect(sbr, _fit_text(status_txt, sf, sbw - 10.0), sf, pal["card"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	# Плашка с названием внизу карточки.
	var plate_h: float = 38.0 if crd.size.y >= 190.0 else 32.0
	var plate: Rect2 = Rect2(crd.position.x + 10.0, crd.end.y - plate_h - 10.0, crd.size.x - 20.0, plate_h)
	_card(plate, Color(0.03, 0.04, 0.07, 0.56), 10)
	# Счётчик одинаковых плодов в тайнике (как в референсе).
	if dup_count > 1 and kind_i == "fruit":
		var cb_sz: float = 28.0
		var cb: Rect2 = Rect2(crd.position.x + 13.0, crd.end.y - plate_h - 10.0 + (plate_h - cb_sz) * 0.5, cb_sz, cb_sz)
		_card(cb, Color(0.03, 0.04, 0.07, 0.78), 8)
		_label_rect(cb, str(dup_count), 13, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	var name_fs: int = 16 if crd.size.x >= 270.0 else 14
	if crd.size.y < 160.0:
		name_fs = 13
	var name_plate: Rect2 = plate
	if dup_count > 1 and kind_i == "fruit":
		name_plate = Rect2(plate.position.x + 30.0, plate.position.y, plate.size.x - 30.0, plate.size.y)
	_label_rect(name_plate, _fit_text(String(it["name"]), name_fs, name_plate.size.x - 16.0), name_fs, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	if selected_i:
		_card(Rect2(crd.position.x + crd.size.x * 0.5 - 16.0, crd.end.y - 6.0, 32.0, 3.0), pal["azure"] as Color, 2)
	_end_scale()
	_push_region("inv_pick_" + key_i, crd, {"key": key_i})


func _draw_inv_filter_popup(drop: Rect2, options: Array[Dictionary], pal: Dictionary) -> void:
	var row_h: float = 34.0
	var pop_h: float = 10.0 + row_h * float(options.size())
	var pop: Rect2 = Rect2(drop.position.x, drop.end.y + 6.0, drop.size.x, pop_h)
	_card(pop, pal["active"] as Color, 12, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 8, Vector2(0.0, 4.0))
	for i in range(options.size()):
		var opt: Dictionary = options[i]
		var oid: String = String(opt["id"])
		var rr: Rect2 = Rect2(pop.position.x + 6.0, pop.position.y + 5.0 + float(i) * row_h, pop.size.x - 12.0, row_h)
		var on_opt: bool = inv_filter == oid
		if on_opt:
			_card(rr, pal["card"] as Color, 8)
		var tcol: Color = pal["text"] as Color if on_opt else pal["on_active"] as Color
		_label(Vector2(rr.position.x + 12.0, rr.position.y + 22.0), _fit_text(String(opt["label"]), 13, rr.size.x - 40.0), 13, tcol)
		if on_opt:
			var ck: Vector2 = Vector2(rr.end.x - 18.0, rr.get_center().y)
			draw_line(ck + Vector2(-5.0, 0.0), ck + Vector2(-1.0, 4.0), pal["accent"] as Color, 2.2, false)
			draw_line(ck + Vector2(-1.0, 4.0), ck + Vector2(6.0, -4.0), pal["accent"] as Color, 2.2, false)
		_push_region("inv_filter_" + oid, rr)


func _modal_inventory(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var text_col: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var nested: Color = pal["nested"] as Color
	var active: Color = pal["active"] as Color
	var azure: Color = pal["azure"] as Color
	var sub: String = "Монеты: %s · %s · %s" % [_fmt(p.coins), Player.hero_display_name(p.selected_hero), _faction_ui_name(p.faction)]
	# Шапка панели.
	var hdr: Rect2 = Rect2(panel.position.x + 14.0, panel.position.y + 12.0, panel.size.x - 28.0, 58.0)
	_card(hdr, nested, 18)
	_card(Rect2(hdr.position.x + 16.0, hdr.position.y + 17.0, 5.0, 24.0), azure, 3)
	_label(Vector2(hdr.position.x + 32.0, hdr.position.y + 37.0), "Инвентарь", 22, text_col)
	_label(Vector2(hdr.end.x - 68.0, hdr.position.y + 35.0), _fit_text(sub, 12, maxf(120.0, hdr.size.x - 320.0)), 12, muted, HORIZONTAL_ALIGNMENT_RIGHT)
	var close_r: Rect2 = Rect2(hdr.end.x - 50.0, hdr.position.y + 9.0, 40.0, 40.0)
	var ps_cl: float = _press_scale("close_modal")
	_begin_scale(close_r.get_center(), ps_cl)
	_card(close_r, active, 12)
	var cc: Vector2 = close_r.get_center()
	draw_line(cc + Vector2(-7.0, -7.0), cc + Vector2(7.0, 7.0), text_col, 2.6, false)
	draw_line(cc + Vector2(7.0, -7.0), cc + Vector2(-7.0, 7.0), text_col, 2.6, false)
	_end_scale()
	_push_region("close_modal", close_r)

	var content_top: float = panel.position.y + 82.0
	var content_bottom: float = panel.end.y - 16.0
	var content_h: float = content_bottom - content_top

	# Вертикальные вкладки-иконки слева (как в референсе, в матовой палитре Sable Fruits).
	var side_w: float = 104.0
	var side: Rect2 = Rect2(panel.position.x + 14.0, content_top, side_w, content_h)
	_card(side, nested, 20)
	var tab_defs: Array[Dictionary] = [
		{"id": "backpack", "name": "Мечи"},
		{"id": "fruits", "name": "Плоды"},
		{"id": "stash", "name": "Тайник"}
	]
	var tab_y: float = side.position.y + 10.0
	var tab_w: float = side.size.x - 16.0
	var tab_h: float = 92.0
	for td in tab_defs:
		var tid: String = String(td["id"])
		var tr: Rect2 = Rect2(side.position.x + 8.0, tab_y, tab_w, tab_h)
		var on_tab: bool = inv_tab == tid
		var ps_t: float = _press_scale("inv_tab_" + tid)
		_begin_scale(tr.get_center(), ps_t)
		if on_tab:
			_card(tr, active, 16)
			_card(Rect2(tr.position.x + tr.size.x * 0.5 - 14.0, tr.end.y - 8.0, 28.0, 3.0), azure, 2)
		_draw_inv_tab_icon(Vector2(tr.get_center().x, tr.position.y + 36.0), tid, on_tab, pal)
		_label(Vector2(tr.get_center().x, tr.position.y + 76.0), String(td["name"]), 13, text_col if on_tab else muted, HORIZONTAL_ALIGNMENT_CENTER)
		_end_scale()
		_push_region("inv_tab_" + tid, tr)
		tab_y += tab_h + 8.0
	var side_hint: String = "Все мечи героя"
	if inv_tab == "fruits":
		side_hint = "Съеденный и в сумке"
	elif inv_tab == "stash":
		side_hint = "Запас плодов"
	_wrap(Rect2(side.position.x + 10.0, side.end.y - 66.0, side.size.x - 20.0, 56.0), side_hint, 10, muted, 3, HORIZONTAL_ALIGNMENT_CENTER)

	var main_x: float = side.end.x + 14.0
	var right: float = panel.end.x - 16.0
	var main_w: float = right - main_x
	var filter_opts: Array[Dictionary] = _inv_filter_options(p)
	var total_items: int = 0
	for fo in filter_opts:
		if String(fo["id"]) == "all":
			total_items = int(fo["count"])
			break
	var cur_filter_label: String = "Все (%d)" % total_items
	for fo2 in filter_opts:
		if String(fo2["id"]) == inv_filter:
			cur_filter_label = String(fo2["label"])
			break
	var top_h: float = 42.0
	var drop_w: float = 230.0
	var drop_rect: Rect2 = Rect2(main_x, content_top, drop_w, top_h)
	var ps_d: float = _press_scale("inv_filter_toggle")
	_begin_scale(drop_rect.get_center(), ps_d)
	_card(drop_rect, active if inv_filter_open else nested, 12)
	_label(Vector2(drop_rect.position.x + 14.0, drop_rect.position.y + 27.0), _fit_text(cur_filter_label, 14, drop_w - 48.0), 14, text_col)
	var ch_c: Vector2 = Vector2(drop_rect.end.x - 20.0, drop_rect.get_center().y)
	if inv_filter_open:
		draw_polyline(PackedVector2Array([ch_c + Vector2(-6.0, 3.0), ch_c + Vector2(0.0, -4.0), ch_c + Vector2(6.0, 3.0)]), text_col, 2.2, false)
	else:
		draw_polyline(PackedVector2Array([ch_c + Vector2(-6.0, -3.0), ch_c + Vector2(0.0, 4.0), ch_c + Vector2(6.0, -3.0)]), text_col, 2.2, false)
	_end_scale()
	_push_region("inv_filter_toggle", drop_rect)

	# Список предметов и постраничная навигация (6 крупных карточек на страницу).
	var items: Array[Dictionary] = _inv_items(p)
	var pages: int = maxi(1, int(ceil(float(items.size()) / float(INV_PAGE_SIZE))))
	inv_page = clampi(inv_page, 0, pages - 1)
	var page_now: int = inv_page
	var nav_w: float = 36.0
	var page_x: float = drop_rect.end.x + 14.0
	var prev_rect: Rect2 = Rect2(page_x, content_top + 3.0, nav_w, 36.0)
	_card(prev_rect, nested, 10)
	var pc: Vector2 = prev_rect.get_center()
	var prev_col: Color = text_col if page_now > 0 else muted
	draw_polyline(PackedVector2Array([pc + Vector2(4.0, -6.0), pc + Vector2(-3.0, 0.0), pc + Vector2(4.0, 6.0)]), prev_col, 2.4, false)
	if page_now > 0:
		_push_region("inv_page_prev", prev_rect)
	_label(Vector2(page_x + nav_w + 55.0, content_top + 27.0), "%d / %d" % [page_now + 1, pages], 13, muted, HORIZONTAL_ALIGNMENT_CENTER)
	var next_rect: Rect2 = Rect2(page_x + nav_w + 110.0, content_top + 3.0, nav_w, 36.0)
	_card(next_rect, nested, 10)
	var nc: Vector2 = next_rect.get_center()
	var next_col: Color = text_col if page_now < pages - 1 else muted
	draw_polyline(PackedVector2Array([nc + Vector2(-4.0, -6.0), nc + Vector2(3.0, 0.0), nc + Vector2(-4.0, 6.0)]), next_col, 2.4, false)
	if page_now < pages - 1:
		_push_region("inv_page_next", next_rect)

	# Строка поиска справа.
	var search_w: float = clampf(main_w - drop_w - 208.0, 150.0, 280.0)
	var search_rect: Rect2 = Rect2(right - search_w, content_top, search_w, top_h)
	_card(search_rect, active if inv_search_focus else nested, 12)
	var mag_c: Vector2 = Vector2(search_rect.position.x + 19.0, search_rect.get_center().y - 1.0)
	draw_arc(mag_c, 5.6, 0.0, TAU, 14, muted, 2.0, false)
	draw_line(mag_c + Vector2(4.0, 4.0), mag_c + Vector2(9.0, 9.0), muted, 2.2, false)
	var s_txt: String = inv_search if inv_search != "" else "Поиск"
	_label(Vector2(search_rect.position.x + 36.0, search_rect.position.y + 27.0), _fit_text(s_txt, 13, search_rect.size.x - 48.0), 13, text_col if inv_search != "" or inv_search_focus else muted)
	if inv_search_focus:
		var cw_txt: float = minf(_tw(inv_search, 13), search_rect.size.x - 48.0)
		draw_line(Vector2(search_rect.position.x + 37.0 + cw_txt, search_rect.position.y + 11.0), Vector2(search_rect.position.x + 37.0 + cw_txt, search_rect.position.y + 29.0), azure, 2.0)
	_push_region("inv_search_toggle", search_rect)

	var grid_top: float = content_top + 52.0
	var grid_h: float = content_bottom - grid_top
	var t: float = clampf(inv_panel_t, 0.0, 1.0)
	var detail_w: float = clampf(main_w * 0.30, 270.0, 330.0)
	var gap_d: float = 14.0
	var grid_small: Rect2 = Rect2(main_x, grid_top, maxf(220.0, main_w - detail_w - gap_d), grid_h)
	var grid_full: Rect2 = Rect2(main_x, grid_top, main_w, grid_h)
	var page_start: int = page_now * INV_PAGE_SIZE
	var page_count: int = mini(INV_PAGE_SIZE, maxi(0, items.size() - page_start))
	if items.is_empty():
		var et: String = "Пока нет мечей"
		var es: String = "Купите меч у дилера или найдите его в мире."
		if inv_tab == "fruits":
			et = "Сумка и съеденный слот пусты"
			es = "Подберите или купите плод — он появится здесь."
		elif inv_tab == "stash":
			et = "Тайник пуст"
			es = "Плоды из сумки можно убрать сюда."
		if inv_search.strip_edges() != "" or inv_filter != "all":
			et = "Ничего не найдено"
			es = "Измените запрос или сбросьте фильтр."
		var ecy: float = grid_top + grid_h * 0.36
		_card(Rect2(main_x + main_w * 0.5 - 52.0, ecy - 52.0, 104.0, 104.0), nested, 24)
		_draw_inv_tab_icon(Vector2(main_x + main_w * 0.5, ecy), inv_tab, true, pal)
		_wrap(Rect2(main_x, ecy + 68.0, main_w, 30.0), et, 18, text_col, 2, HORIZONTAL_ALIGNMENT_CENTER)
		_wrap(Rect2(main_x + main_w * 0.18, ecy + 104.0, main_w * 0.64, 54.0), es, 13, muted, 3, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var dup_counts: Dictionary = {}
		if inv_tab == "stash":
			for st_it in _inv_collect(p, "stash"):
				var sid_d: String = String(st_it["id"])
				dup_counts[sid_d] = int(dup_counts.get(sid_d, 0)) + 1
		for slot in range(page_count):
			var it: Dictionary = items[page_start + slot]
			var rf: Rect2 = _inv_card_rect(grid_full, slot, page_count, 12.0)
			var rs: Rect2 = _inv_card_rect(grid_small, slot, page_count, 12.0)
			var cpos: Vector2 = rf.position.lerp(rs.position, t)
			var csize: Vector2 = rf.size.lerp(rs.size, t)
			var crd: Rect2 = Rect2(cpos, csize)
			if t > 0.02 and crd.end.x > main_x + main_w - detail_w * t + 1.0:
				continue
			var dup_n: int = int(dup_counts.get(String(it["id"]), 1))
			_inv_draw_card(crd, pal, p, it, dup_n)

	# Правая выдвижная карточка деталей.
	var detail_item: Dictionary = {}
	if inv_sel != "":
		detail_item = _inv_find_item(p, inv_sel)
		if not detail_item.is_empty():
			_inv_last_item = detail_item
	elif t > 0.01:
		detail_item = _inv_last_item
	if t > 0.015 and not detail_item.is_empty():
		var slide_x: float = (1.0 - t) * (detail_w + 26.0)
		var dr: Rect2 = Rect2(right - detail_w + slide_x, grid_top, detail_w, grid_h)
		_draw_inventory_detail(dr, pal, p, detail_item)

	# Выпадающий список редкостей поверх сетки.
	if inv_filter_open:
		_push_region("inv_filter_dismiss", Rect2(Vector2.ZERO, size))
		_draw_inv_filter_popup(drop_rect, filter_opts, pal)


func _inv_item_mastery(p: Player, item: Dictionary) -> float:
	if p == null:
		return 0.0
	if String(item.get("kind", "")) == "sword":
		return p.sword_mastery
	return p.get_fruit_mastery(String(item.get("id", "")))


func _draw_inventory_detail(dr: Rect2, pal: Dictionary, p: Player, item: Dictionary) -> void:
	var kind: String = String(item["kind"])
	var id: String = String(item["id"])
	var rarity: String = String(item["rarity"])
	var rcol: Color = SwordData.rarity_color(rarity) if kind == "sword" else FruitData.rarity_color(rarity)
	var rname: String = SwordData.rarity_name(rarity) if kind == "sword" else FruitData.rarity_name(rarity)
	var text_col: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	_card(dr, pal["nested"] as Color, 20, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 10, Vector2(0.0, 4.0))
	# Крестик закрытия панели деталей.
	var close_r: Rect2 = Rect2(dr.end.x - 44.0, dr.position.y + 12.0, 32.0, 32.0)
	_card(close_r, pal["active"] as Color, 8)
	var cc: Vector2 = close_r.get_center()
	draw_line(cc + Vector2(-6.0, -6.0), cc + Vector2(6.0, 6.0), text_col, 2.6, false)
	draw_line(cc + Vector2(6.0, -6.0), cc + Vector2(-6.0, 6.0), text_col, 2.6, false)
	_push_region("inv_close_detail", close_r)
	# Крупный процедурный рисунок предмета на тонированной плитке редкости.
	var tile: Rect2 = Rect2(dr.position.x + (dr.size.x - 124.0) * 0.5, dr.position.y + 18.0, 124.0, 124.0)
	_card(tile, (pal["nested"] as Color).lerp(rcol, 0.26), 22)
	var ic: Vector2 = tile.get_center()
	if kind == "sword":
		SwordVisuals.draw_sword_icon(self, id, ic, 104.0, _now_t())
	else:
		FruitVisuals.draw_fruit_icon(self, id, ic, 86.0, _now_t())
	_label(Vector2(dr.position.x, dr.position.y + 164.0), rname, 11, rcol.lightened(0.20), HORIZONTAL_ALIGNMENT_CENTER)
	var nm: String = String(item["name"])
	_label(Vector2(dr.position.x, dr.position.y + 188.0), _fit_text(nm, 19, dr.size.x - 24.0), 19, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	var desc: String = ""
	if kind == "sword":
		desc = String(SwordData.sword(id).get("desc", ""))
	else:
		desc = String(FruitData.fruit(id).get("desc", ""))
	_wrap(Rect2(dr.position.x + 18.0, dr.position.y + 198.0, dr.size.x - 36.0, 40.0), desc, 11, muted, 2, HORIZONTAL_ALIGNMENT_CENTER)
	# Мастерство.
	var mastery: float = _inv_item_mastery(p, item)
	var my: float = dr.position.y + 246.0
	_label(Vector2(dr.position.x + 18.0, my), "Уровень мастерства: %.0f" % mastery, 12, text_col)
	var mbar: Rect2 = Rect2(dr.position.x + 18.0, my + 8.0, dr.size.x - 36.0, 8.0)
	_card(mbar, pal["active"] as Color, 4)
	var m_ratio: float = 0.0
	if kind == "sword":
		m_ratio = clampf(mastery / 100.0, 0.0, 1.0)
	else:
		m_ratio = clampf(mastery / 70.0, 0.0, 1.0)
	if m_ratio > 0.0:
		_card(Rect2(mbar.position.x, mbar.position.y, maxf(8.0, mbar.size.x * m_ratio), 8.0), rcol.darkened(0.05), 4)
	# Скиллы Z / X / C (и V / F у дракона) с уровнем открытия.
	var sy: float = my + 42.0
	_label(Vector2(dr.position.x + 18.0, sy), "Навыки", 13, text_col)
	sy += 10.0
	var keys_k: Array[String] = ["Z", "X", "C", "V", "F"]
	var s_names: Array[String] = ["", "", "", "", ""]
	var s_unlock: Array[String] = ["открыт", "открыт", "открыт", "открыт", "открыт"]
	var s_open: Array[bool] = [true, true, true, true, true]
	var rows_n: int = 3
	if kind == "sword":
		var sskills: Array = SwordData.sword(id).get("skills", []) as Array
		for s in range(mini(2, sskills.size())):
			s_names[s] = String((sskills[s] as Dictionary).get("name", "Навык"))
		s_names[2] = "Комбо-серия"
		var combo_open: bool = p.sword_mastery >= 20.0
		s_open[2] = combo_open
		s_unlock[2] = "открыт" if combo_open else "маст. 20"
		rows_n = 3
	else:
		var fskills: Array = FruitData.fruit(id).get("skills", []) as Array
		rows_n = maxi(3, mini(5, fskills.size()))
		for s in range(mini(rows_n, fskills.size())):
			s_names[s] = String((fskills[s] as Dictionary).get("name", "Навык"))
			var th: float = FruitData.mastery_threshold(s, id)
			var op: bool = mastery >= th
			s_open[s] = op
			s_unlock[s] = "открыт" if op else "маст. %.0f" % th
	for s in range(rows_n):
		var row_y: float = sy + float(s) * 30.0
		var open_s: bool = s_open[s]
		var kc: Color = pal["card"] as Color if open_s else pal["active"] as Color
		draw_circle(Vector2(dr.position.x + 29.0, row_y + 12.0), 11.0, kc)
		_label(Vector2(dr.position.x + 29.0, row_y + 16.0), keys_k[s], 11, rcol.lightened(0.25) if open_s else muted, HORIZONTAL_ALIGNMENT_CENTER)
		_label(Vector2(dr.position.x + 46.0, row_y + 16.0), _fit_text(s_names[s], 12, dr.size.x - 148.0), 12, text_col if open_s else muted)
		_label(Vector2(dr.end.x - 16.0, row_y + 16.0), s_unlock[s], 10, pal["accent"] as Color if open_s else muted, HORIZONTAL_ALIGNMENT_RIGHT)
	# Главная кнопка действия.
	var btn_y: float = dr.end.y - 60.0
	var btn_h: float = 44.0
	var by: float = dr.position.y + 246.0 + 42.0 + 10.0 + float(rows_n) * 30.0 + 10.0
	if kind == "sword":
		var br: Rect2 = Rect2(dr.position.x + 16.0, maxf(btn_y, by), dr.size.x - 32.0, btn_h)
		if p.equipped_sword == id:
			_btn(br, "inv_sword_unequip", "Снять", "secondary", pal, {}, 15)
		else:
			_btn(br, "inv_sword_equip_" + id, "Экипировать", "primary", pal, {}, 15)
	else:
		var where: String = String(item.get("where", "stash"))
		var idx: int = int(item.get("index", -1))
		var meta_f: Dictionary = {"where": where, "index": idx}
		var gap_b: float = 6.0
		var bw: float = (dr.size.x - 32.0 - gap_b * 2.0) / 3.0
		var fby: float = maxf(btn_y, by)
		if where == "eaten":
			_btn(Rect2(dr.position.x + 16.0, fby, dr.size.x - 32.0, btn_h), "inv_fruit_eaten_info", "Съеденный плод · слот [3]", "disabled", pal, {}, 13, false)
		else:
			_btn(Rect2(dr.position.x + 16.0, fby, bw, btn_h), "inv_fruit_eat", "Съесть", "primary", pal, meta_f, 11)
			if where == "held":
				_btn(Rect2(dr.position.x + 16.0 + bw + gap_b, fby, bw, btn_h), "inv_fruit_store", "В тайник", "secondary", pal, meta_f, 10)
			else:
				_btn(Rect2(dr.position.x + 16.0 + bw + gap_b, fby, bw, btn_h), "inv_fruit_bag", "В сумку", "secondary", pal, meta_f, 10)
			_btn(Rect2(dr.position.x + 16.0 + (bw + gap_b) * 2.0, fby, bw, btn_h), "inv_fruit_drop", "Выбросить", "danger", pal, meta_f, 10)


func _modal_character(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var hero_title: String = Player.hero_display_name(p.selected_hero)
	var fac_show: String = _faction_ui_name(p.faction)
	var sub: String = "Lv.%d · %s · %s · Монеты: %s" % [p.level, hero_title, fac_show, _fmt(p.coins)]
	_modal_header(panel, "Персонаж", sub, pal, true)
	var top: float = panel.position.y + 86.0
	var col_h: float = panel.end.y - 24.0 - top
	var left_w: float = 340.0
	var left: Rect2 = Rect2(panel.position.x + 28.0, top, left_w, col_h)
	_card(left, pal["active"] as Color, 22)
	var lx: float = left.position.x + 18.0
	_label(Vector2(lx, left.position.y + 34.0), "Характеристики", 16, pal["text"] as Color)
	var sp_col: Color = pal["muted"] as Color
	if p.stat_points > 0:
		sp_col = Color("#B0740E")
	_label(Vector2(left.end.x - 18.0, left.position.y + 34.0), "Очки: %d" % p.stat_points, 14, sp_col, HORIZONTAL_ALIGNMENT_RIGHT)
	var stat_rows: Array[Dictionary] = [
		{"id": "stat_melee", "key": "melee", "name": "Ближний бой", "desc": "Урон меча и ударов"},
		{"id": "stat_defense", "key": "defense", "name": "Защита", "desc": "Здоровье и снижение урона"},
		{"id": "stat_sword", "key": "sword", "name": "Мастерство меча", "desc": "Скорость и сила комбо"},
		{"id": "stat_fruit", "key": "fruit", "name": "Сила плода", "desc": "Урон навыков плода"}
	]
	var ry: float = left.position.y + 48.0
	var row_step: float = 60.0
	for row in stat_rows:
		var rr: Rect2 = Rect2(lx, ry, left.size.x - 36.0, row_step - 8.0)
		_card(rr, pal["card"] as Color, 22)
		_label(Vector2(rr.position.x + 14.0, rr.position.y + 23.0), String(row["name"]), 14, pal["text"] as Color)
		_label(Vector2(rr.position.x + 14.0, rr.position.y + 40.0), String(row["desc"]), 11, pal["muted"] as Color)
		var val: int = int(p.stats.get(String(row["key"]), 1))
		_label(Vector2(rr.end.x - 76.0, rr.position.y + 31.0), "%d" % val, 20, pal["accent"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		var plus_rect: Rect2 = Rect2(rr.end.x - 58.0, rr.position.y + 9.0, 46.0, 36.0)
		_btn(plus_rect, String(row["id"]), "+", "gold" if p.stat_points > 0 else "disabled", pal, {}, 20)
		ry += row_step
	var home_txt: String = "Точка дома: не задана"
	if p.home_island_id != "":
		home_txt = "Точка дома: %s" % _island_name(p.home_island_id)
	_label(Vector2(lx, left.end.y - 38.0), "Здоровье: %d / %d" % [int(ceil(p.hp)), int(round(p.max_hp))], 13, pal["good"] as Color)
	_label(Vector2(lx, left.end.y - 18.0), _fit_text(home_txt, 12, left.size.x - 36.0), 12, pal["muted"] as Color)

	var right: Rect2 = Rect2(left.end.x + 20.0, top, panel.end.x - 28.0 - (left.end.x + 20.0), col_h)
	_card(right, pal["active"] as Color, 22)
	var rx: float = right.position.x + 18.0
	# Смена героини без потери уровня и плодов: фото текущей героини + кнопки.
	_label(Vector2(rx, right.position.y + 32.0), "Герой: %s" % hero_title, 16, pal["text"] as Color)
	var port_w: float = 74.0
	var port_rect: Rect2 = Rect2(right.end.x - port_w - 12.0, right.position.y + 8.0, port_w, 74.0)
	_card(port_rect, pal["nested"] as Color, 16)
	ChubrikVisuals.draw_chubrik(self, Vector2(port_rect.get_center().x, port_rect.end.y - 6.0), 0.72, p.selected_hero, Vector2.RIGHT, _now_t(), "fight", 0, 0.0, 0.3, 0.0, 1)
	var hgap: float = 8.0
	var hbw: float = (right.size.x - 30.0 - hgap - port_w - 6.0) * 0.5
	var hby: float = right.position.y + 42.0
	_btn(Rect2(rx - 4.0, hby, hbw, 34.0), "hero_izumi", "Соболь", "primary" if p.selected_hero != "akari" else "secondary", pal, {}, 13)
	_btn(Rect2(rx - 4.0 + hbw + hgap, hby, hbw, 34.0), "hero_akari", "Персик", "primary" if p.selected_hero == "akari" else "secondary", pal, {}, 13)
	_label(Vector2(rx, right.position.y + 96.0), "Смена сохраняет уровень, плоды и техники", 11, pal["muted"] as Color)
	var ty: float = right.position.y + 106.0
	var tech_defs: Array[Dictionary] = [
		{"key": "aura", "name": "Аура", "on": p.aura_active},
		{"key": "instinct", "name": "Инстинкт", "on": p.instinct_active},
		{"key": "air_jump", "name": "Воздушный прыжок", "on": true}
	]
	for td in tech_defs:
		var key: String = String(td["key"])
		var learned: bool = bool(p.techniques.get(key, false))
		var tr: Rect2 = Rect2(rx - 6.0, ty, right.size.x - 24.0, 38.0)
		_card(tr, pal["card"] as Color, 22)
		_label(Vector2(tr.position.x + 14.0, tr.position.y + 24.0), String(td["name"]), 14, pal["text"] as Color)
		var st: String = "не изучено"
		var stc: Color = pal["muted"] as Color
		if learned:
			if (key == "aura" or key == "instinct") and bool(td["on"]):
				st = "активно"
			else:
				st = "изучено"
			stc = pal["good"] as Color
		_label(Vector2(tr.end.x - 12.0, tr.position.y + 24.0), st, 12, stc, HORIZONTAL_ALIGNMENT_RIGHT)
		ty += 44.0
	var by: float = ty + 2.0
	var boat_name: String = String(Boat.type_info(p.active_boat_type).get("name", "Лодка"))
	var sword_txt: String = "нет (купите у Дилера мечей)"
	if p.has_sword():
		sword_txt = "%s · заточка +%d" % [SwordData.sword_name(p.equipped_sword), p.weapon_level]
	var eaten_txt: String = FruitData.fruit_name(p.eaten_fruit_id) if p.eaten_fruit_id != "" else "нет"
	var held_txt: String = FruitData.fruit_name(p.held_fruit_id) if p.held_fruit_id != "" else "пусто"
	var info_lines: Array[String] = [
		"Меч: %s" % sword_txt,
		"Мастерство меча: %.0f" % p.sword_mastery,
		"Съеденный плод [3]: %s" % eaten_txt,
		"Плод в сумке [4]: %s" % held_txt,
		"Плоды в сундуке: %d" % p.fruit_inventory.size(),
		"Лодка: %s" % boat_name,
		"Выполнено квестов: %d" % _quests_done_total()
	]
	for ln in info_lines:
		_label(Vector2(rx, by + 11.0), _fit_text(ln, 12, right.size.x - 40.0), 12, pal["muted"] as Color)
		by += 20.0
	var tech_btn: Rect2 = Rect2(rx - 4.0, right.end.y - 58.0, right.size.x - 28.0, 44.0)
	_btn(tech_btn, "open_techniques", "Открыть техники", "secondary", pal, {}, 15)


# ---------------------------------------------------------------------------
# Модалка: техники / учитель техник
# ---------------------------------------------------------------------------

func _modal_techniques(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var is_teacher: bool = modal_kind == "teacher"
	var title: String = "Учитель техник" if is_teacher else "Техники"
	var sub: String = "Монеты: %s" % _fmt(p.coins)
	if is_teacher:
		sub = "%s · %s · Монеты: %s" % [modal_npc, _island_name(modal_island), _fmt(p.coins)]
	_modal_header(panel, title, sub, pal, true)
	var cards_top: float = panel.position.y + 86.0
	if is_teacher:
		cards_top = panel.position.y + 104.0
		_wrap(Rect2(panel.position.x + 28.0, panel.position.y + 68.0, panel.size.x - 56.0, 36.0), "Наставник обучает техникам за монеты. Изученные Ауру и Инстинкт можно включать и выключать здесь или в меню «Техники».", 12, pal["muted"] as Color, 2, HORIZONTAL_ALIGNMENT_LEFT)
	var card_h: float = minf(332.0, panel.end.y - 26.0 - cards_top)
	var defs: Array[Dictionary] = [
		{"key": "aura", "name": "Аура", "desc": "Усиливает урон плодов на 20% и добавляет воздушные прыжки. Можно переключать.", "color": Color("#B08CFF")},
		{"key": "instinct", "name": "Инстинкт", "desc": "Добавляет заряды рывка и шанс уклониться от урона. Можно переключать.", "color": Color("#8CCBFF")},
		{"key": "air_jump", "name": "Воздушный прыжок", "desc": "Позволяет прыгать в воздухе: до 2 раз, а при активной Ауре — до 3.", "color": Color("#7DE2A8")}
	]
	var gap: float = 14.0
	var cw: float = (panel.size.x - 56.0 - gap * 2.0) / 3.0
	for i in range(3):
		var d: Dictionary = defs[i]
		var key: String = String(d["key"])
		var col: Color = d["color"] as Color
		var cr: Rect2 = Rect2(panel.position.x + 28.0 + float(i) * (cw + gap), cards_top, cw, card_h)
		var learned: bool = bool(p.techniques.get(key, false))
		var active_now: bool = false
		if key == "aura":
			active_now = p.aura_active
		elif key == "instinct":
			active_now = p.instinct_active
		_card(cr, pal["active"] as Color, 22, col if (learned and active_now) else pal["active"] as Color, 2 if (learned and active_now) else 0)
		var ic: Vector2 = Vector2(cr.get_center().x, cr.position.y + 54.0)
		draw_circle(ic, 30.0, col)
		_draw_tech_icon(ic, key, Color(1.0, 1.0, 1.0, 0.96))
		_label(Vector2(cr.get_center().x, cr.position.y + 112.0), String(d["name"]), 18, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		_wrap(Rect2(cr.position.x + 18.0, cr.position.y + 126.0, cr.size.x - 36.0, 92.0), String(d["desc"]), 13, pal["muted"] as Color, 5, HORIZONTAL_ALIGNMENT_CENTER)
		var price: int = game.technique_price(key)
		var br: Rect2 = Rect2(cr.position.x + 16.0, cr.end.y - 118.0, cr.size.x - 32.0, 46.0)
		if not learned:
			var can: bool = p.coins >= price
			_btn(br, "learn_" + key, "Изучить · %s" % _fmt(price), "gold" if can else "secondary", pal, {}, 15)
			_label(Vector2(cr.get_center().x, cr.end.y - 46.0), "Цена: %s монет" % _fmt(price), 12, pal["muted"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		elif key == "aura" or key == "instinct":
			_btn(br, "toggle_" + key, "Включено" if active_now else "Выключено", "primary" if active_now else "secondary", pal, {}, 15)
			_label(Vector2(cr.get_center().x, cr.end.y - 46.0), "Нажмите, чтобы переключить", 12, pal["muted"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_btn(br, "learn_" + key, "Изучено", "disabled", pal, {}, 15)
			_label(Vector2(cr.get_center().x, cr.end.y - 46.0), "Действует автоматически", 12, pal["muted"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	if not is_teacher and cards_top + card_h + 6.0 < panel.end.y - 24.0:
		_label(Vector2(panel.get_center().x, cards_top + card_h + 24.0), "Новые техники открываются у учителя на Зимнем острове", 12, pal["muted"] as Color, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Модалка: торговец лодок
# ---------------------------------------------------------------------------

func _modal_boat_shop(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var sub: String = "%s · %s · Монеты: %s" % [modal_npc, _island_name(modal_island), _fmt(p.coins)]
	_modal_header(panel, "Торговец лодок", sub, pal, true)
	var top: float = panel.position.y + 86.0
	var avail_h: float = panel.end.y - top - 42.0
	var card_h: float = clampf(avail_h, 236.0, 322.0)
	var types: Array[Dictionary] = Boat.all_types()
	var gap: float = 14.0
	var cw: float = (panel.size.x - 56.0 - gap * 2.0) / 3.0
	for i in range(types.size()):
		var info: Dictionary = types[i]
		var tid: String = String(info.get("id", "sloop"))
		var col: Color = info.get("color", Color("#7CE8FF")) as Color
		var price: int = int(info.get("price", 0))
		var owned: bool = p.owned_boats.has(tid)
		var is_active: bool = p.active_boat_type == tid
		var cr: Rect2 = Rect2(panel.position.x + 28.0 + float(i) * (cw + gap), top, cw, card_h)
		_card(cr, pal["active"] as Color, 22, col if is_active else pal["active"] as Color, 2 if is_active else 0)
		var tc: Vector2 = Vector2(cr.get_center().x, cr.position.y + 62.0)
		_draw_boat_emblem(tc, tid, col, 1.2)
		_label(Vector2(cr.get_center().x, cr.position.y + 122.0), String(info.get("name", "Лодка")), 18, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		_wrap(Rect2(cr.position.x + 18.0, cr.position.y + 134.0, cr.size.x - 36.0, 44.0), String(info.get("desc", "")), 12, pal["muted"] as Color, 2, HORIZONTAL_ALIGNMENT_CENTER)
		var stats_txt: String = "Скорость: %d · Прочность: %d" % [int(info.get("speed", 0)), int(info.get("hp", 0))]
		_label(Vector2(cr.get_center().x, cr.position.y + 198.0), _fit_text(stats_txt, 12, cr.size.x - 24.0), 12, pal["accent"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		var br: Rect2 = Rect2(cr.position.x + 16.0, cr.end.y - 68.0, cr.size.x - 32.0, 44.0)
		if owned:
			_btn(br, "boat_" + tid, "Вызвать бесплатно", "primary", pal, {"type_id": tid}, 15)
		else:
			var buy_label: String = "Купить за %d монет" % price
			if price <= 0 or p.coins >= price:
				_btn(br, "boat_" + tid, buy_label, "gold", pal, {"type_id": tid}, 14)
			else:
				_btn(br, "boat_" + tid, buy_label, "secondary", pal, {"type_id": tid}, 14)
		var status_txt: String = "Куплена" if owned else "Не куплена"
		if owned and is_active:
			status_txt = "Куплена · Активна"
		_label(Vector2(cr.get_center().x, cr.end.y - 12.0), status_txt, 11, pal["muted"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	var foot: String = "Лодка появляется у причала этого острова. Активная: %s" % String(Boat.type_info(p.active_boat_type).get("name", ""))
	_label(Vector2(panel.position.x + 28.0, panel.end.y - 16.0), _fit_text(foot, 12, panel.size.x - 56.0), 12, pal["muted"] as Color)


# ---------------------------------------------------------------------------
# Модалка: оружейник (заточка меча и лечение)
# ---------------------------------------------------------------------------

func _modal_weapon(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var sub: String = "%s · %s · Монеты: %s" % [modal_npc, _island_name(modal_island), _fmt(p.coins)]
	_modal_header(panel, "Оружейник", sub, pal, true)
	var top: float = panel.position.y + 88.0
	var gap: float = 16.0
	var cw: float = (panel.size.x - 56.0 - gap) * 0.5
	var ch: float = panel.end.y - top - 26.0
	var cr1: Rect2 = Rect2(panel.position.x + 28.0, top, cw, ch)
	_card(cr1, pal["active"] as Color, 22)
	var c1: Vector2 = Vector2(cr1.get_center().x, cr1.position.y + 62.0)
	draw_line(c1 + Vector2(-24.0, 24.0), c1 + Vector2(24.0, -24.0), Color("#E8F1FA"), 6.0, false)
	draw_line(c1 + Vector2(-13.0, -5.0), c1 + Vector2(5.0, 13.0), Color("#F2C14E"), 5.0, false)
	draw_line(c1 + Vector2(-24.0, 24.0), c1 + Vector2(-33.0, 33.0), Color("#8B6B45"), 5.0, false)
	draw_circle(c1 + Vector2(-34.0, 34.0), 5.0, Color("#F2C14E"))
	_label(Vector2(cr1.get_center().x, cr1.position.y + 128.0), "Меч +%d / +10" % p.weapon_level, 20, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	_wrap(Rect2(cr1.position.x + 22.0, cr1.position.y + 142.0, cr1.size.x - 44.0, 44.0), "Заточка усиливает урон и скорость меча. Каждый следующий уровень дороже.", 13, pal["muted"] as Color, 3, HORIZONTAL_ALIGNMENT_CENTER)
	var maxed: bool = p.weapon_level >= 10
	var wcost: int = game.weapon_upgrade_cost()
	var br1: Rect2 = Rect2(cr1.position.x + 18.0, cr1.end.y - 68.0, cr1.size.x - 36.0, 48.0)
	if maxed:
		_btn(br1, "weapon_upgrade", "Максимальная заточка", "disabled", pal, {}, 15)
	else:
		_btn(br1, "weapon_upgrade", "Заточить · %s" % _fmt(wcost), "gold" if p.coins >= wcost else "secondary", pal, {}, 15)
	var cr2: Rect2 = Rect2(cr1.end.x + gap, top, cw, ch)
	_card(cr2, pal["active"] as Color, 22)
	var c2: Vector2 = Vector2(cr2.get_center().x, cr2.position.y + 62.0)
	draw_circle(c2, 30.0, Color("#E85D6A"))
	draw_line(c2 + Vector2(0.0, -16.0), c2 + Vector2(0.0, 16.0), Color(1.0, 1.0, 1.0, 1.0), 7.0, false)
	draw_line(c2 + Vector2(-16.0, 0.0), c2 + Vector2(16.0, 0.0), Color(1.0, 1.0, 1.0, 1.0), 7.0, false)
	_label(Vector2(cr2.get_center().x, cr2.position.y + 128.0), "Лечение · 80 монет", 20, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	_wrap(Rect2(cr2.position.x + 22.0, cr2.position.y + 142.0, cr2.size.x - 44.0, 44.0), "Полностью восстанавливает здоровье героя.", 13, pal["muted"] as Color, 3, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Vector2(cr2.get_center().x, cr2.position.y + 210.0), "Здоровье: %d / %d" % [int(ceil(p.hp)), int(round(p.max_hp))], 14, pal["good"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
	var full_hp: bool = p.hp >= p.max_hp - 0.5
	var br2: Rect2 = Rect2(cr2.position.x + 18.0, cr2.end.y - 68.0, cr2.size.x - 36.0, 48.0)
	_btn(br2, "heal_buy", "Здоровье полное" if full_hp else "Вылечиться · 80", "disabled" if full_hp else "primary", pal, {}, 15)


# ---------------------------------------------------------------------------
# Модалка: торговец плодами
# ---------------------------------------------------------------------------

func _modal_fruit_shop(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var sub: String = "%s · %s · Монеты: %s" % [modal_npc, _island_name(modal_island), _fmt(p.coins)]
	_modal_header(panel, "Торговец плодами", sub, pal, true)
	var all_fruits: Dictionary = FruitData.fruits()
	var ids: Array[String] = []
	for key in all_fruits.keys():
		ids.append(String(key))
	var cols: int = 4
	var gap: float = 12.0
	var top: float = panel.position.y + 84.0
	var avail_h: float = panel.end.y - top - 22.0
	var rows: int = int(ceil(float(ids.size()) / float(cols)))
	var cw: float = (panel.size.x - 56.0 - gap * float(cols - 1)) / float(cols)
	var ch: float = (avail_h - gap * float(rows - 1)) / float(rows)
	for i in range(ids.size()):
		var fid: String = ids[i]
		var fd: Dictionary = all_fruits[fid] as Dictionary
		var rarity: String = String(fd.get("rarity", "common"))
		var price: int = game.fruit_price(fid)
		var rr: int = i / cols
		var cc: int = i % cols
		var cr: Rect2 = Rect2(panel.position.x + 28.0 + float(cc) * (cw + gap), top + float(rr) * (ch + gap), cw, ch)
		_card(cr, pal["active"] as Color, 22)
		var fc: Vector2 = Vector2(cr.position.x + 34.0, cr.position.y + 34.0)
		FruitVisuals.draw_fruit_icon(self, fid, fc, 40.0, _now_t() + float(i) * 0.37)
		_label(Vector2(cr.position.x + 62.0, cr.position.y + 28.0), _fit_text(String(fd.get("name", "Плод")), 16, cr.size.x - 74.0), 16, pal["text"] as Color)
		var rc: Color = FruitData.rarity_color(rarity).darkened(0.28)
		_label(Vector2(cr.position.x + 62.0, cr.position.y + 45.0), FruitData.rarity_name(rarity), 11, rc)
		_wrap(Rect2(cr.position.x + 16.0, cr.position.y + 62.0, cr.size.x - 32.0, 48.0), String(fd.get("desc", "")), 11, pal["muted"] as Color, 3)
		var br: Rect2 = Rect2(cr.position.x + 14.0, cr.end.y - 54.0, cr.size.x - 28.0, 40.0)
		_btn(br, "buy_fruit_" + fid, "Купить · %s" % _fmt(price), "gold" if p.coins >= price else "secondary", pal, {"fruit_id": fid}, 13)


# ---------------------------------------------------------------------------
# Модалка: квест
# ---------------------------------------------------------------------------

func _modal_quest(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var iid: String = _modal_quest_island()
	var isl: Dictionary = WorldData.island_by_id(iid)
	var title: String = "Журнал квестов"
	var sub: String = "Первое море"
	if modal_npc != "":
		title = "Квест от: %s" % modal_npc
	if not isl.is_empty():
		sub = "%s · Lv. %d–%d" % [String(isl.get("name", "")), int(isl.get("level_min", 1)), int(isl.get("level_max", 700))]
	_modal_header(panel, title, sub, pal, true)
	if isl.is_empty():
		_wrap(Rect2(panel.position.x + 28.0, panel.position.y + 96.0, panel.size.x - 56.0, 70.0), "Здесь пока нет заданий. Исследуйте острова Первого моря и загляните к другим квестодателям.", 15, pal["muted"] as Color, 3)
		return
	var offers: Array[Dictionary] = game.quest_offers(iid)
	if offers.is_empty():
		var need_lv: int = maxi(1, int(isl.get("level_min", 1)))
		var locked_txt: String = "Здесь пока нет доступных заданий."
		if p.level < need_lv:
			locked_txt = "Квесты острова «%s» откроются на Lv. %d. Ваш уровень: Lv. %d." % [String(isl.get("name", "Остров")), need_lv, p.level]
		_wrap(Rect2(panel.position.x + 28.0, panel.position.y + 96.0, panel.size.x - 56.0, 70.0), locked_txt, 15, pal["muted"] as Color, 3)
		return
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var accent: Color = pal["accent"] as Color
	var top: float = panel.position.y + 86.0
	var list_rect: Rect2 = Rect2(panel.position.x + 24.0, top, panel.size.x - 48.0, panel.end.y - 22.0 - top)
	var n: int = offers.size()
	var gap: float = 10.0
	var ch: float = (list_rect.size.y - gap * float(n - 1)) / float(n)
	if ch > 190.0:
		ch = 190.0
	for i in range(n):
		var off: Dictionary = offers[i]
		var oid: String = String(off.get("id", ""))
		var cr: Rect2 = Rect2(list_rect.position.x, list_rect.position.y + float(i) * (ch + gap), list_rect.size.x, ch)
		_card(cr, pal["active"] as Color, 22)
		var is_active: bool = game.quest_offer_is_active(iid, oid)
		var was_done: bool = game.quest_offer_completed(iid, oid)
		var target_n: int = maxi(1, int(off.get("count", 1)))
		var cur_n: int = game.quest_progress if is_active else (target_n if was_done else 0)
		var btn_w: float = clampf(cr.size.x * 0.24, 158.0, 196.0)
		var bx: float = cr.end.x - 14.0 - btn_w
		var text_x: float = cr.position.x + 18.0
		var text_w: float = bx - 14.0 - text_x
		# Бейдж типа квеста справа от заголовка.
		var badge_txt: String = "Босс" if String(off.get("type", "mob")) == "boss" else "Мобы"
		var bw: float = _tw(badge_txt, 11) + 18.0
		var badge_rect: Rect2 = Rect2(bx - 14.0 - bw, cr.position.y + 12.0, bw, 22.0)
		_label(Vector2(text_x, cr.position.y + 28.0), _fit_text(String(off.get("title", "Квест")), 17, text_w - bw - 8.0), 17, text)
		_card(badge_rect, pal["card"] as Color, 11)
		_label_rect(badge_rect, badge_txt, 11, accent, HORIZONTAL_ALIGNMENT_CENTER)
		_wrap(Rect2(text_x, cr.position.y + 38.0, text_w, 34.0), String(off.get("desc", "")), 11, muted, 2)
		# Строка цели и прогресса.
		var goal_y: float = cr.end.y - 46.0
		var goal_txt: String = "Цель: победить врагов — %d (Lv. %d)" % [target_n, int(off.get("level", 1))]
		var goal_col: Color = accent
		if is_active:
			goal_txt = "Прогресс: %d / %d" % [mini(cur_n, target_n), target_n]
			goal_col = Color("#B0740E")
		elif was_done:
			goal_txt = "Выполнено ранее · доступно повторение"
			goal_col = pal["good"] as Color
		_label(Vector2(text_x, goal_y), _fit_text(goal_txt, 12, text_w), 12, goal_col)
		if is_active and ch >= 118.0:
			var bar: Rect2 = Rect2(text_x, goal_y + 7.0, text_w, 7.0)
			_card(bar, pal["card"] as Color, 4)
			var ratio: float = clampf(float(cur_n) / float(maxi(target_n, 1)), 0.0, 1.0)
			if ratio > 0.0:
				_card(Rect2(bar.position.x, bar.position.y, maxf(8.0, bar.size.x * ratio), bar.size.y), pal["good"] as Color, 4)
		var reward_txt: String = "Награда: +%d XP · +%s монет" % [int(off.get("xp_reward", 0)), _fmt(int(off.get("coin_reward", 0)))]
		_label(Vector2(text_x, cr.end.y - 14.0), _fit_text(reward_txt, 12, text_w), 12, muted)
		# Кнопка взятия / мгновенного повтора в 1 тап.
		var btn_h: float = 44.0
		var br: Rect2 = Rect2(bx, cr.get_center().y - btn_h * 0.5, btn_w, btn_h)
		if is_active:
			_btn(br, "quest_take_" + oid, "Активен: %d / %d" % [mini(game.quest_progress, game.quest_target), maxi(1, game.quest_target)], "secondary", pal, {"offer_id": oid}, 13)
		elif was_done:
			_btn(br, "quest_take_" + oid, "Взять снова", "gold", pal, {"offer_id": oid}, 15)
		else:
			_btn(br, "quest_take_" + oid, "Взять", "primary", pal, {"offer_id": oid}, 15)
	var foot_y: float = list_rect.position.y + float(n) * ch + gap * float(n - 1) + 16.0
	if foot_y <= panel.end.y - 4.0:
		var foot: String = "Награда сразу после убийства нужного числа врагов · выполнено квестов: %d" % _quests_done_total()
		_label(Vector2(panel.get_center().x, foot_y), _fit_text(foot, 11, panel.size.x - 60.0), 11, muted, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Модалка: портальный переход
# ---------------------------------------------------------------------------

func _modal_portal(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	_modal_header(panel, "Портальный переход", "Выберите остров Первого моря · Монеты: %s" % _fmt(p.coins), pal, true)
	var list: Array[Dictionary] = WorldData.islands()
	var cols: int = 2
	var gap: float = 8.0
	var top: float = panel.position.y + 84.0
	var bottom: float = panel.end.y - 20.0
	var rows: int = int(ceil(float(list.size()) / float(cols)))
	var cw: float = (panel.size.x - 56.0 - 14.0) / 2.0
	var ch: float = (bottom - top - gap * float(rows - 1)) / float(rows)
	for i in range(list.size()):
		var isl: Dictionary = list[i]
		var iid: String = String(isl.get("id", ""))
		var col: int = i % cols
		var row: int = i / cols
		var cr: Rect2 = Rect2(panel.position.x + 28.0 + float(col) * (cw + 14.0), top + float(row) * (ch + gap), cw, ch)
		var is_current: bool = game.active_quest_island == iid
		var completed: bool = _island_quests_done(iid)
		var id: String = "portal_to_" + iid
		var ps: float = _press_scale(id)
		_begin_scale(cr.get_center(), ps)
		_card(cr, pal["active"] as Color, 8, pal["accent"] as Color if is_current else pal["active"] as Color, 2 if is_current else 0)
		var tx: float = cr.position.x + 16.0
		var name_fs: int = 15
		if ch < 48.0:
			name_fs = 12
		elif ch < 60.0:
			name_fs = 13
		_label(Vector2(tx, cr.position.y + ch * 0.5 - 3.0), _fit_text(String(isl.get("name", "Остров")), name_fs, cr.size.x - 30.0), name_fs, pal["text"] as Color)
		var lvl_txt: String = "Lv. %d–%d" % [int(isl.get("level_min", 1)), int(isl.get("level_max", 700))]
		if is_current:
			lvl_txt += " · квест"
		elif completed:
			lvl_txt += " · есть победы"
		var lvl_col: Color = pal["accent"] as Color
		if completed:
			lvl_col = pal["good"] as Color
		_label(Vector2(tx, cr.position.y + ch * 0.5 + 14.0), lvl_txt, 11, lvl_col)
		_end_scale()
		_push_region(id, cr, {"island_id": iid})


# ---------------------------------------------------------------------------
# Модалка: плоды (текущий плод и сундук)
# ---------------------------------------------------------------------------

func _modal_fruits(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var cur_name: String = FruitData.fruit_name(p.eaten_fruit_id) if p.eaten_fruit_id != "" else "нет"
	var held_name: String = FruitData.fruit_name(p.held_fruit_id) if p.held_fruit_id != "" else "пусто"
	var sub: String = "Съеден [3]: %s · В сумке [4]: %s · Сундук: %d" % [cur_name, held_name, p.fruit_inventory.size()]
	_modal_header(panel, "Плоды", sub, pal, true)
	var top: float = panel.position.y + 84.0
	var col_h: float = panel.end.y - 22.0 - top
	var left_w: float = 276.0
	var left: Rect2 = Rect2(panel.position.x + 28.0, top, left_w, col_h)
	_card(left, pal["active"] as Color, 22)
	var lx: float = left.position.x + 18.0
	_label(Vector2(lx, left.position.y + 32.0), "Съеденный плод · слот [3]", 15, pal["text"] as Color)
	if p.eaten_fruit_id != "":
		var fd: Dictionary = FruitData.fruit(p.eaten_fruit_id)
		var col: Color = fd.get("color", Color("#8CCBFF")) as Color
		var rarity: String = String(fd.get("rarity", "common"))
		var fc: Vector2 = Vector2(lx + 22.0, left.position.y + 62.0)
		FruitVisuals.draw_fruit_icon(self, p.eaten_fruit_id, fc, 42.0, _now_t())
		_label(Vector2(lx + 50.0, left.position.y + 62.0), _fit_text(String(fd.get("name", "Плод")), 19, left.size.x - 86.0), 19, pal["text"] as Color)
		var rc: Color = FruitData.rarity_color(rarity).darkened(0.28)
		_label(Vector2(lx + 50.0, left.position.y + 80.0), FruitData.rarity_name(rarity), 12, rc)
		_wrap(Rect2(lx, left.position.y + 98.0, left.size.x - 36.0, 54.0), String(fd.get("desc", "")), 12, pal["muted"] as Color, 3)
		var mastery: float = p.get_fruit_mastery(p.eaten_fruit_id)
		var my: float = left.position.y + 168.0
		_label(Vector2(lx, my), "Мастерство: %.0f" % mastery, 13, pal["text"] as Color)
		var mbar: Rect2 = Rect2(lx, my + 10.0, left.size.x - 36.0, 10.0)
		_card(mbar, pal["card"] as Color, 8)
		var mr: float = clampf(mastery / 70.0, 0.0, 1.0)
		if mr > 0.0:
			_card(Rect2(mbar.position.x, mbar.position.y, maxf(10.0, mbar.size.x * mr), mbar.size.y), col, 8)
		var skills: Array = fd.get("skills", []) as Array
		var sy: float = my + 44.0
		var keys_l: Array[String] = ["Z", "X", "C", "V", "F"]
		for s in range(skills.size()):
			var sk: Dictionary = skills[s] as Dictionary
			var th: float = FruitData.mastery_threshold(s, p.eaten_fruit_id)
			var open_s: bool = mastery >= th
			var sk_col: Color = pal["text"] as Color if open_s else pal["muted"] as Color
			_label(Vector2(lx, sy), _fit_text("%s · %s" % [keys_l[s % keys_l.size()], String(sk.get("name", "Навык"))], 13, left.size.x - 98.0), 13, sk_col)
			var th_txt: String = "открыт" if open_s else "маст. %.0f" % th
			_label(Vector2(left.end.x - 18.0, sy), th_txt, 11, pal["accent"] as Color if open_s else pal["muted"] as Color, HORIZONTAL_ALIGNMENT_RIGHT)
			sy += 24.0
		var hint_y: float = maxf(sy + 2.0, left.end.y - 42.0)
		var hint_keys: String = "Z/X/C/V/F" if p.eaten_fruit_id == Player.DRAGON_ID else "Z/X/C"
		_wrap(Rect2(lx, hint_y, left.size.x - 36.0, 42.0), "Навыки %s — в слоте [3]. Съешьте другой плод, чтобы заменить текущий." % hint_keys, 11, pal["muted"] as Color, 3)
	else:
		_wrap(Rect2(lx, left.position.y + 48.0, left.size.x - 36.0, 120.0), "Герой пока не съел ни одного плода. Подберите или купите плод: он попадёт в сумку [4], оттуда его можно съесть и открыть слот [3].", 13, pal["muted"] as Color, 6)

	var right: Rect2 = Rect2(left.end.x + 16.0, top, panel.end.x - 28.0 - (left.end.x + 16.0), col_h)
	_card(right, pal["active"] as Color, 22)
	var rx: float = right.position.x + 16.0
	_label(Vector2(rx, right.position.y + 30.0), "Сундук плодов", 15, pal["text"] as Color)
	var pages: int = _fruit_pages()
	_label(Vector2(right.end.x - 16.0, right.position.y + 30.0), "Стр. %d / %d" % [fruit_page + 1, pages], 12, pal["muted"] as Color, HORIZONTAL_ALIGNMENT_RIGHT)
	var inv: Array[String] = p.fruit_inventory
	if inv.is_empty():
		_wrap(Rect2(rx, right.position.y + 50.0, right.size.x - 32.0, 120.0), "Сундук пуст. Новый плод сначала попадает в сумку [4] (только один), а если она занята — сюда. Отсюда плод можно съесть или выбросить.", 13, pal["muted"] as Color, 6)
	else:
		var grid_top: float = right.position.y + 44.0
		var page_bottom: float = right.end.y - 58.0
		var cgap: float = 10.0
		var cw: float = (right.size.x - 32.0 - cgap) / 2.0
		var chh: float = (page_bottom - grid_top - cgap * 2.0) / 3.0
		var start_i: int = fruit_page * FRUIT_PAGE_SIZE
		for slot in range(FRUIT_PAGE_SIZE):
			var idx: int = start_i + slot
			if idx >= inv.size():
				break
			var fid: String = inv[idx]
			var fd2: Dictionary = FruitData.fruit(fid)
			var rarity2: String = String(fd2.get("rarity", "common"))
			var gc: int = slot % 2
			var gr: int = slot / 2
			var cr: Rect2 = Rect2(rx + float(gc) * (cw + cgap), grid_top + float(gr) * (chh + cgap), cw, chh)
			_card(cr, pal["card"] as Color, 22)
			var dot: Vector2 = Vector2(cr.position.x + 26.0, cr.position.y + 26.0)
			FruitVisuals.draw_fruit_icon(self, fid, dot, 32.0, _now_t() + float(idx) * 0.31)
			_label(Vector2(cr.position.x + 46.0, cr.position.y + 22.0), _fit_text(String(fd2.get("name", "Плод")), 15, cr.size.x - 60.0), 15, pal["text"] as Color)
			var rc2: Color = FruitData.rarity_color(rarity2).darkened(0.28)
			_label(Vector2(cr.position.x + 46.0, cr.position.y + 38.0), FruitData.rarity_name(rarity2), 11, rc2)
			var bw: float = (cr.size.x - 28.0 - 8.0) * 0.5
			var eat_r: Rect2 = Rect2(cr.position.x + 14.0, cr.end.y - 42.0, bw, 32.0)
			var drop_r: Rect2 = Rect2(cr.position.x + 14.0 + bw + 8.0, cr.end.y - 42.0, bw, 32.0)
			_btn(eat_r, "fruit_eat_%d" % idx, "Съесть", "primary", pal, {"index": idx}, 12)
			_btn(drop_r, "fruit_drop_%d" % idx, "Выбросить", "danger", pal, {"index": idx}, 12)
	if pages > 1:
		var nav_y: float = right.end.y - 48.0
		var nav_w: float = 104.0
		var prev_r: Rect2 = Rect2(rx, nav_y, nav_w, 36.0)
		var next_r: Rect2 = Rect2(right.end.x - 16.0 - nav_w, nav_y, nav_w, 36.0)
		_btn(prev_r, "fruit_page_prev", "‹ Назад", "secondary", pal, {}, 13, fruit_page > 0)
		_btn(next_r, "fruit_page_next", "Вперёд ›", "secondary", pal, {}, 13, fruit_page < pages - 1)


# ---------------------------------------------------------------------------
# Модалка: Дилер мечей
# ---------------------------------------------------------------------------

func _modal_sword_dealer(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var sub: String = "%s · %s · Монеты: %s" % [modal_npc if modal_npc != "" else "Дилер мечей", _island_name(modal_island), _fmt(p.coins)]
	_modal_header(panel, "Дилер мечей", sub, pal, true)
	var stock: Array[String] = SwordData.dealer_stock(modal_island)
	if stock.is_empty():
		_wrap(Rect2(panel.position.x + 28.0, panel.position.y + 100.0, panel.size.x - 56.0, 80.0), "Сегодня клинков в продаже нет. Загляните к дилеру на другом острове.", 15, pal["muted"] as Color, 3)
		return
	var gap: float = 12.0
	var n: int = stock.size()
	var cols: int = 1 if n == 1 else 2
	var rows: int = int(ceil(float(n) / float(cols)))
	var top: float = panel.position.y + 84.0
	var avail_h: float = panel.end.y - top - 22.0
	var cw: float = (panel.size.x - 56.0 - gap * float(cols - 1)) / float(cols)
	if cols == 1:
		cw = minf(cw, 460.0)
	var ch: float = (avail_h - gap * float(rows - 1)) / float(rows)
	var start_x: float = panel.position.x + 28.0
	if cols == 1:
		start_x = panel.get_center().x - cw * 0.5
	for i in range(n):
		var sid: String = stock[i]
		var sdata: Dictionary = SwordData.sword(sid)
		if sdata.is_empty():
			continue
		var rr: int = i / cols
		var cc: int = i % cols
		var cr: Rect2 = Rect2(start_x + float(cc) * (cw + gap), top + float(rr) * (ch + gap), cw, ch)
		_card(cr, pal["active"] as Color, 22)
		var pad: float = 18.0
		var ix: float = cr.position.x + pad
		var iy: float = cr.position.y + pad
		var scol: Color = sdata.get("color", Color("#E8F4FF")) as Color
		var icon_rect: Rect2 = Rect2(ix, iy, 56.0, 56.0)
		_card(icon_rect, pal["card"] as Color, 16)
		var ic: Vector2 = icon_rect.get_center()
		draw_line(ic + Vector2(-14.0, 16.0), ic + Vector2(14.0, -16.0), scol.darkened(0.25), 4.2, false)
		draw_line(ic + Vector2(-16.0, 8.0), ic + Vector2(-8.0, 16.0), scol.darkened(0.35), 3.0, false)
		draw_circle(ic + Vector2(-15.0, 17.0), 3.2, scol.darkened(0.35))
		var sname: String = String(sdata.get("name", "Меч"))
		var rarity: String = String(sdata.get("rarity", "common"))
		var price: int = int(sdata.get("price", 0))
		_label(Vector2(ix + 70.0, iy + 22.0), _fit_text(sname, 18, cr.size.x - 190.0), 18, pal["text"] as Color)
		_label(Vector2(ix + 70.0, iy + 42.0), SwordData.rarity_name(rarity), 11, SwordData.rarity_color(rarity).darkened(0.28))
		_label(Vector2(cr.end.x - pad, iy + 22.0), "%s мон." % _fmt(price), 14, Color("#C98A12"), HORIZONTAL_ALIGNMENT_RIGHT)
		_label(Vector2(ix, iy + 84.0), "Урон %.0f · Дальность %.0f" % [float(sdata.get("damage", 0.0)), float(sdata.get("range", 0.0))], 12, pal["text"] as Color)
		_wrap(Rect2(ix, iy + 94.0, cr.size.x - pad * 2.0, 36.0), String(sdata.get("desc", "")), 12, pal["muted"] as Color, 2)
		var btn_y: float = cr.end.y - 54.0
		var btn_h: float = 40.0
		var sk_top: float = iy + 140.0
		var sk_area_h: float = maxf(40.0, btn_y - sk_top - 6.0)
		var skills: Array = sdata.get("skills", []) as Array
		var row_h: float = clampf(sk_area_h / maxf(1.0, float(skills.size())), 34.0, 58.0)
		var keys_s: Array[String] = ["Z", "X"]
		for s in range(skills.size()):
			var sk: Dictionary = skills[s] as Dictionary
			var sy: float = sk_top + float(s) * row_h
			var sk_col: Color = sk.get("color", scol) as Color
			draw_circle(Vector2(ix + 10.0, sy + 15.0), 9.5, pal["card"] as Color)
			_label(Vector2(ix + 10.0, sy + 19.0), keys_s[s % 2], 10, sk_col.darkened(0.35), HORIZONTAL_ALIGNMENT_CENTER)
			_label(Vector2(ix + 26.0, sy + 19.0), _fit_text(String(sk.get("name", "Навык")), 13, cr.size.x - pad * 2.0 - 26.0), 13, pal["text"] as Color)
			if row_h >= 46.0:
				_wrap(Rect2(ix + 26.0, sy + 24.0, cr.size.x - pad * 2.0 - 26.0, row_h - 26.0), String(sk.get("desc", "")), 11, pal["muted"] as Color, 1)
		var btn_rect: Rect2 = Rect2(cr.position.x + pad, btn_y, cr.size.x - pad * 2.0, btn_h)
		if p.owned_swords.has(sid):
			if p.equipped_sword == sid:
				_btn(btn_rect, "equip_sword_%s" % sid, "Экипирован", "disabled", pal, {}, 15, false)
			else:
				_btn(btn_rect, "equip_sword_%s" % sid, "Экипировать", "secondary", pal, {}, 15)
		else:
			var buy_style: String = "gold" if p.coins >= price else "secondary"
			_btn(btn_rect, "buy_sword_%s" % sid, "Купить · %s" % _fmt(price), buy_style, pal, {}, 15)


# ---------------------------------------------------------------------------
# Модалка: крутильщик плодов (гача с барабаном редкостей)
# ---------------------------------------------------------------------------

func _modal_spinner(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var title: String = "Крутильщик плодов"
	var sub: String = "%s · %s" % [modal_npc if modal_npc != "" else "Крутильщик", _island_name(modal_island)]
	_modal_header(panel, title, sub, pal, true)
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var accent: Color = pal["accent"] as Color
	var cx: float = panel.get_center().x
	var now: float = Time.get_unix_time_from_system()
	var ready_in: float = maxf(0.0, p.gacha_ready_at - now)
	var cost: int = game.gacha_cost()
	var info_txt: String = "Монеты: %s · Цена вращения: %s" % [_fmt(p.coins), _fmt(cost)]
	if ready_in > 0.0:
		info_txt += " · Перезарядка: %d с" % int(ceil(ready_in))
	_label(Vector2(cx, panel.position.y + 84.0), _fit_text(info_txt, 13, panel.size.x - 80.0), 13, muted, HORIZONTAL_ALIGNMENT_CENTER)

	# --- Барабан редкостей ---
	var drum: Rect2 = Rect2(panel.position.x + 28.0, panel.position.y + 96.0, panel.size.x - 56.0, 142.0)
	_card(drum, pal["active"] as Color, 22)
	var inner: Rect2 = Rect2(drum.position.x + 10.0, drum.position.y + 10.0, drum.size.x - 20.0, drum.size.y - 20.0)
	var cells: Array[Dictionary] = _strip_cells()
	if spin_state == "result" and not spin_result.is_empty():
		var cidx: int = posmod(int(round(drum_offset / CELL_W)), cells.size())
		cells[cidx] = {"rarity": String(spin_result.get("rarity", "common")), "fruit_id": String(spin_result.get("id", ""))}
	var dcx: float = drum.get_center().x
	for i in range(cells.size()):
		var base_x: float = float(i) * CELL_W - drum_offset
		base_x = fposmod(base_x + STRIP_W * 0.5, STRIP_W) - STRIP_W * 0.5
		var cell_rect: Rect2 = Rect2(dcx + base_x - CELL_W * 0.5 + 5.0, inner.position.y, CELL_W - 10.0, inner.size.y)
		if not inner.intersects(cell_rect):
			continue
		var vis: Rect2 = cell_rect.intersection(inner)
		if vis.size.x < 10.0:
			continue
		var rarity: String = String(cells[i].get("rarity", "common"))
		var fid: String = String(cells[i].get("fruit_id", "whirlwind"))
		var fd: Dictionary = FruitData.fruit(fid)
		var rcol: Color = FruitData.rarity_color(rarity)
		var cell_bg: Color = rcol.lightened(0.80)
		_card(vis, cell_bg, 16)
		if vis.size.x > 58.0:
			var ccx: float = vis.get_center().x
			FruitVisuals.draw_fruit_icon(self, fid, Vector2(ccx, vis.position.y + 42.0), 42.0, _now_t() + float(i) * 0.27)
			if spin_state == "spinning":
				_label(Vector2(ccx, vis.position.y + 84.0), "?", 18, text, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				_label(Vector2(ccx, vis.position.y + 84.0), _fit_text(String(fd.get("name", "Плод")), 12, vis.size.x - 10.0), 12, text, HORIZONTAL_ALIGNMENT_CENTER)
				_label(Vector2(ccx, vis.position.y + 103.0), FruitData.rarity_name(rarity), 10, rcol.darkened(0.25), HORIZONTAL_ALIGNMENT_CENTER)
	# Золотая рамка-окошко вокруг центральной ячейки (без прозрачной заливки поверх плода).
	var center_frame: Rect2 = Rect2(dcx - CELL_W * 0.5 + 4.0, drum.position.y + 5.0, CELL_W - 8.0, drum.size.y - 10.0)
	var gold: Color = Color("#F2A93B")
	_card(Rect2(center_frame.position.x - 5.0, center_frame.position.y - 5.0, 5.0, center_frame.size.y + 10.0), gold, 3)
	_card(Rect2(center_frame.end.x, center_frame.position.y - 5.0, 5.0, center_frame.size.y + 10.0), gold, 3)
	_card(Rect2(center_frame.position.x - 5.0, center_frame.position.y - 5.0, center_frame.size.x + 10.0, 5.0), gold, 3)
	_card(Rect2(center_frame.position.x - 5.0, center_frame.end.y, center_frame.size.x + 10.0, 5.0), gold, 3)
	draw_colored_polygon(PackedVector2Array([Vector2(dcx - 11.0, drum.position.y - 3.0), Vector2(dcx + 11.0, drum.position.y - 3.0), Vector2(dcx, drum.position.y + 12.0)]), gold)
	draw_colored_polygon(PackedVector2Array([Vector2(dcx - 11.0, drum.end.y + 3.0), Vector2(dcx + 11.0, drum.end.y + 3.0), Vector2(dcx, drum.end.y - 12.0)]), gold)

	# --- Информация под барабаном ---
	var ry: float = drum.end.y + 12.0
	var area_h: float = panel.end.y - 86.0 - ry
	if spin_state == "result" and not spin_result.is_empty():
		var res_rect: Rect2 = Rect2(panel.position.x + 28.0, ry, panel.size.x - 56.0, minf(area_h, 150.0))
		_card(res_rect, pal["active"] as Color, 22)
		var rfid: String = String(spin_result.get("id", ""))
		var rfd: Dictionary = FruitData.fruit(rfid)
		var rrar: String = String(spin_result.get("rarity", "common"))
		var rdx: float = res_rect.position.x + 56.0
		FruitVisuals.draw_fruit_icon(self, rfid, Vector2(rdx, res_rect.position.y + 54.0), 64.0, _now_t())
		_label(Vector2(rdx + 52.0, res_rect.position.y + 38.0), _fit_text("Выпал плод: %s" % FruitData.fruit_name(rfid), 20, res_rect.size.x - 140.0), 20, text)
		var rrcol: Color = FruitData.rarity_color(rrar).darkened(0.28)
		var where_txt: String = "в сумку · слот [4]" if p.held_fruit_id == rfid else "в сундук"
		_label(Vector2(rdx + 52.0, res_rect.position.y + 58.0), "%s · %s" % [FruitData.rarity_name(rrar), where_txt], 13, rrcol)
		_wrap(Rect2(res_rect.position.x + 22.0, res_rect.position.y + 78.0, res_rect.size.x - 44.0, 44.0), String(rfd.get("desc", "")), 13, muted, 2)
	elif spin_state == "spinning":
		_label(Vector2(cx, ry + minf(area_h, 150.0) * 0.5 + 6.0), "Барабан крутится...", 17, accent, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var idle_rect: Rect2 = Rect2(panel.position.x + 28.0, ry, panel.size.x - 56.0, minf(area_h, 150.0))
		_card(idle_rect, pal["active"] as Color, 22)
		_wrap(Rect2(idle_rect.position.x + 24.0, idle_rect.position.y + 14.0, idle_rect.size.x - 48.0, 100.0), "Барабан выбирает физический плод по редкости: обычный, необычный, редкий или легендарный. Каждый плод даёт три навыка Z / X / C, которые открываются по мере мастерства. Выпавший плод можно сразу съесть, хранить в сундуке или выбросить.", 13, muted, 5, HORIZONTAL_ALIGNMENT_CENTER)

	# --- Кнопки ---
	var by: float = panel.end.y - 62.0
	var bh: float = 48.0
	if spin_state == "spinning":
		_label(Vector2(cx, by + 30.0), "Кручение...", 16, muted, HORIZONTAL_ALIGNMENT_CENTER)
	elif spin_state == "result":
		var total_w: float = panel.size.x - 56.0
		var bgap: float = 12.0
		var bw: float = (total_w - bgap * 2.0) / 3.0
		var bx: float = panel.position.x + 28.0
		_btn(Rect2(bx, by, bw, bh), "spin_eat", "Съесть", "primary", pal, {}, 16)
		_btn(Rect2(bx + bw + bgap, by, bw, bh), "spin_store", "Хранить", "secondary", pal, {}, 16)
		_btn(Rect2(bx + (bw + bgap) * 2.0, by, bw, bh), "spin_drop", "Выбросить", "danger", pal, {}, 16)
	else:
		var can_spin: bool = ready_in <= 0.0 and p.coins >= cost
		var br: Rect2 = Rect2(cx - 200.0, by, 400.0, bh)
		_btn(br, "spin_start", "Крутить · %s" % _fmt(cost), "gold" if can_spin else "disabled", pal, {}, 17)


# ---------------------------------------------------------------------------
# Тосты
# ---------------------------------------------------------------------------

func _draw_toasts(pal: Dictionary) -> void:
	if toasts.is_empty():
		return
	var sw: float = size.x
	var sh: float = size.y
	var bottom_mode: bool = modal_kind != ""
	var f: Font = ThemeDB.fallback_font
	var n: int = toasts.size()
	for i in range(n):
		var item: Dictionary = toasts[i]
		var age: float = float(item.get("t", 0.0))
		var life: float = float(item.get("life", 2.8))
		var alpha: float = clampf(minf(age / 0.16, (life - age) / 0.32), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var txt: String = String(item.get("text", ""))
		var fs: int = 15
		var max_w: float = sw - 80.0
		var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		while fs > 11 and tw > max_w - 44.0:
			fs -= 1
			tw = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bw: float = minf(tw + 44.0, max_w)
		var bh: float = 38.0
		var cx: float = sw * 0.5
		var cy: float = 138.0 + float(i) * 46.0
		if bottom_mode:
			cy = sh - 42.0 - float(n - 1 - i) * 46.0
		var rect: Rect2 = Rect2(cx - bw * 0.5, cy - bh * 0.5, bw, bh)
		var bg: Color = pal["card"] as Color
		bg.a = alpha
		var shadow: Color = pal["shadow"] as Color
		_card(rect, bg, 19, Color(0.0, 0.0, 0.0, 0.0), 0, Color(shadow.r, shadow.g, shadow.b, shadow.a * alpha), 6, Vector2(0.0, 3.0))
		var fg: Color = pal["text"] as Color
		fg.a = alpha
		_label_rect(rect, _fit_text(txt, fs, bw - 22.0), fs, fg, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Экран аккаунта: «Регистрация» / «Вход»
# ---------------------------------------------------------------------------

func _draw_auth_field(box: Rect2, field_id: String, value: String, placeholder: String, focused: bool, secret: bool, pal: Dictionary) -> void:
	var nested: Color = pal["nested"] as Color
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	_card(box, pal["active"] as Color if focused else nested, 12, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 3, Vector2(0.0, 1.5))
	var shown: String = value
	if secret and not auth_show_pass and value != "":
		var dots: String = ""
		for _i in range(value.length()):
			dots += "•"
		shown = dots
	var has_eye: bool = secret
	var max_w: float = box.size.x - 26.0 - (46.0 if has_eye else 0.0)
	var disp: String = shown if shown != "" else placeholder
	var col: Color = text if shown != "" else muted
	_label(Vector2(box.position.x + 14.0, box.position.y + box.size.y * 0.5 + 4.5), _fit_text(disp, 14, max_w), 14, col)
	if focused:
		var cw: float = minf(_tw(shown, 14), max_w)
		draw_line(Vector2(box.position.x + 15.0 + cw, box.position.y + 12.0), Vector2(box.position.x + 15.0 + cw, box.position.y + box.size.y - 12.0), pal["azure"] as Color, 2.0)
	if has_eye:
		var er: Rect2 = Rect2(box.end.x - 44.0, box.position.y + 2.0, 40.0, box.size.y - 4.0)
		var ec: Vector2 = er.get_center()
		var ps: float = _press_scale("auth_eye")
		_begin_scale(ec, ps)
		draw_arc(ec, 8.5, 0.0, TAU, 18, text if auth_show_pass else muted, 2.0, false)
		draw_circle(ec, 3.4, pal["azure"] as Color if auth_show_pass else muted)
		if not auth_show_pass:
			draw_line(ec + Vector2(-9.0, 9.0), ec + Vector2(9.0, -9.0), pal["azure"] as Color, 2.2, false)
		_end_scale()
		_push_region("auth_eye", er)
	_push_region(field_id, box)


func _draw_auth_screen(pal: Dictionary) -> void:
	var sw: float = size.x
	var sh: float = size.y
	# Глубокий тёмный фон с мягким градиентом.
	var top_bg: Color = Color("#0B111A")
	var bot_bg: Color = Color("#06070A")
	for i in range(24):
		var f: float = float(i) / 23.0
		draw_rect(Rect2(0.0, sh * f, sw, sh / 24.0 + 1.0), top_bg.lerp(bot_bg, f))
	var cw: float = minf(468.0, sw - 32.0)
	var ch: float = minf(612.0, sh - 24.0)
	var card: Rect2 = Rect2((sw - cw) * 0.5, (sh - ch) * 0.5, cw, ch)
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var azure: Color = pal["azure"] as Color
	_card(card, pal["card"] as Color, 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 16, Vector2(0.0, 8.0))
	var cx: float = card.get_center().x
	_draw_logo(Vector2(cx, card.position.y + 62.0), 78.0)
	_label(Vector2(cx, card.position.y + 126.0), "Sable Fruits", 30, text, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Vector2(cx, card.position.y + 150.0), "Аккаунт героя · отдельное сохранение и рейтинг", 12, muted, HORIZONTAL_ALIGNMENT_CENTER)
	# Вкладки «Регистрация» / «Вход».
	var tab_y: float = card.position.y + 172.0
	var tab_gap: float = 10.0
	var tab_w: float = (cw - 56.0 - tab_gap) * 0.5
	var tab_reg: Rect2 = Rect2(card.position.x + 28.0, tab_y, tab_w, 42.0)
	var tab_log: Rect2 = Rect2(card.position.x + 28.0 + tab_w + tab_gap, tab_y, tab_w, 42.0)
	_btn(tab_reg, "auth_tab_register", "Регистрация", "primary" if auth_mode == "register" else "secondary", pal, {}, 15)
	_btn(tab_log, "auth_tab_login", "Вход", "primary" if auth_mode == "login" else "secondary", pal, {}, 15)
	var fy: float = card.position.y + 236.0
	var fx: float = card.position.x + 28.0
	var fw: float = cw - 56.0
	if auth_mode == "register":
		_label(Vector2(fx, fy - 8.0), "Ник", 11, muted)
		_draw_auth_field(Rect2(fx, fy, fw, 46.0), "auth_field_nick", auth_nick, "Например, Соболь", auth_focus == "nick", false, pal)
		fy += 72.0
		_label(Vector2(fx, fy - 8.0), "@юзер (нижний регистр)", 11, muted)
		_draw_auth_field(Rect2(fx, fy, fw, 46.0), "auth_field_user", ("@" + auth_user) if auth_user != "" else "", "@username", auth_focus == "user", false, pal)
		fy += 72.0
		_label(Vector2(fx, fy - 8.0), "Пароль", 11, muted)
		_draw_auth_field(Rect2(fx, fy, fw, 46.0), "auth_field_pass", auth_pass, "Минимум 4 символа", auth_focus == "pass", true, pal)
		fy += 72.0
	else:
		_label(Vector2(fx, fy - 8.0), "@юзер", 11, muted)
		_draw_auth_field(Rect2(fx, fy, fw, 46.0), "auth_field_user", ("@" + auth_user) if auth_user != "" else "", "@username", auth_focus == "user", false, pal)
		fy += 72.0
		_label(Vector2(fx, fy - 8.0), "Пароль", 11, muted)
		_draw_auth_field(Rect2(fx, fy, fw, 46.0), "auth_field_pass", auth_pass, "Ваш пароль", auth_focus == "pass", true, pal)
		fy += 72.0
	if auth_error != "":
		_label(Vector2(cx, fy + 4.0), _fit_text(auth_error, 12, fw), 12, pal["danger"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		fy += 22.0
	var submit_r: Rect2 = Rect2(fx, minf(fy + 8.0, card.end.y - 108.0), fw, 48.0)
	_btn(submit_r, "auth_submit", "Создать аккаунт" if auth_mode == "register" else "Войти", "primary", pal, {}, 17)
	_label(Vector2(cx, card.end.y - 34.0), "Пароль хранится как SHA-256 с солью · сохранение user://save_<юзер>.json", 10, muted, HORIZONTAL_ALIGNMENT_CENTER)
	_label(Vector2(cx, card.end.y - 18.0), "Поля ввода работают с экранной клавиатурой и клавиатурой устройства", 10, muted, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Главное меню над живым морем
# ---------------------------------------------------------------------------

func _draw_menu_action(rect: Rect2, id: String, label: String, style: String, pal: Dictionary) -> void:
	var t: float = float(_menu_anim.get(id, 1.0))
	var k: float = clampf(t, 0.0, 1.0)
	var c1: float = 1.70158
	var c3: float = c1 + 1.0
	var e: float = 1.0 + c3 * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)
	if k >= 1.0:
		e = 1.0
	var sc: float = 1.0 - 0.04 * (1.0 - e)
	var off: float = 10.0 * (1.0 - e)
	var r: Rect2 = Rect2(rect.position + Vector2(off, 0.0), rect.size)
	_begin_scale(r.get_center(), sc)
	var bg: Color = pal["accent"] as Color if style == "primary" else pal["active"] as Color
	var fg: Color = pal["on_accent"] as Color if style == "primary" else pal["on_active"] as Color
	_card(r, bg, 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 8, Vector2(0.0, 4.0))
	var fs: int = 19 if style == "primary" else 16
	_label(Vector2(r.position.x + 24.0, r.position.y + r.size.y * 0.5 + float(fs) * 0.35), _fit_text(label, fs, r.size.x - 48.0), fs, fg)
	if style == "primary":
		# Маленькая стрелка «играть».
		var ac: Vector2 = Vector2(r.end.x - 28.0, r.get_center().y)
		draw_colored_polygon(PackedVector2Array([ac + Vector2(-7.0, -10.0), ac + Vector2(11.0, 0.0), ac + Vector2(-7.0, 10.0)]), fg)
	_end_scale()
	_push_region(id, rect)


func _draw_menu_screen(pal: Dictionary) -> void:
	var sw: float = size.x
	var sh: float = size.y
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var azure: Color = pal["azure"] as Color
	# Живое море просвечивает сквозь лёгкое затемнение.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.04, 0.28))
	var left_bg: Color = Color(0.02, 0.025, 0.04, 0.42)
	draw_rect(Rect2(0.0, 0.0, sw * 0.44, sh), left_bg)
	_draw_logo(Vector2(76.0, 64.0), 54.0)
	_label(Vector2(116.0, 60.0), "Sable Fruits", 24, text)
	_label(Vector2(116.0, 80.0), "Море ждёт своего героя", 12, muted)
	# Левая пружинная колонка.
	var bx: float = 64.0
	var bw: float = minf(360.0, sw * 0.30)
	var bh: float = 58.0
	var gap: float = 12.0
	var defs: Array[Dictionary] = [
		{"id": "menu_play", "label": "Играть", "style": "primary"},
		{"id": "menu_settings", "label": "Настройки", "style": "secondary"},
		{"id": "menu_telegram", "label": "Telegram-канал", "style": "secondary"},
		{"id": "menu_switch", "label": "Сменить аккаунт", "style": "secondary"}
	]
	var total_h: float = float(defs.size()) * bh + float(defs.size() - 1) * gap
	var by: float = sh * 0.5 - total_h * 0.5 + 14.0
	for bd in defs:
		_draw_menu_action(Rect2(bx, by, bw, bh), String(bd["id"]), String(bd["label"]), String(bd["style"]), pal)
		by += bh + gap
	# Справа крупный логотип с дыханием по вертикали.
	var now: float = _now_t()
	var breathe: float = sin(now * 1.5) * 8.0
	var logo_s: float = clampf(sw * 0.32, 240.0, 430.0)
	var right_x: float = sw * 0.72
	var right_y: float = sh * 0.40 + breathe
	_draw_logo(Vector2(right_x, right_y), logo_s)
	# Подпись активного аккаунта.
	var nick: String = "Гость"
	var uname: String = ""
	if game.accounts != null and game.accounts.is_logged_in():
		nick = game.accounts.active_nick()
		uname = "@" + game.accounts.active_username()
	var plate_r: Rect2 = Rect2(right_x - 190.0, right_y + logo_s * 0.5 + 22.0, 380.0, 96.0)
	_card(plate_r, Color(0.03, 0.035, 0.048, 0.78), 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 8, Vector2(0.0, 4.0))
	_label(Vector2(right_x, plate_r.position.y + 26.0), "Аккаунт: %s" % _fit_text(nick, 19, 340.0), 19, text, HORIZONTAL_ALIGNMENT_CENTER)
	var line2: String = uname if uname != "" else "без аккаунта"
	if game.net != null:
		line2 += " · " + game.net.player_rank_title()
	_label(Vector2(right_x, plate_r.position.y + 48.0), _fit_text(line2, 12, 340.0), 12, muted, HORIZONTAL_ALIGNMENT_CENTER)
	if game.net != null:
		var line3: String = "Баунти %d · Честь %d · PvP-бонус +%d%%" % [game.net.bounty, game.net.honor, game.net.pvp_bonus_percent()]
		_label(Vector2(right_x, plate_r.position.y + 72.0), _fit_text(line3, 12, 340.0), 12, azure, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Экран загрузки: градиент #4B92D6→#3A7FC4, контуры островов, шаги 1/3..3/3
# ---------------------------------------------------------------------------

func _draw_island_outline(cx: float, base_y: float, width: float, height: float, col: Color, thick: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(33):
		var t: float = float(i) / 32.0
		var x: float = cx + (t - 0.5) * width
		var y: float = base_y - sin(t * PI) * height * (0.78 + 0.22 * sin(t * PI * 2.0))
		pts.append(Vector2(x, y))
	draw_polyline(pts, col, thick, false)
	# Пальма: ствол и листья-дуги.
	var top: Vector2 = Vector2(cx + width * 0.05, base_y - height * 0.78)
	draw_line(Vector2(cx + width * 0.02, base_y - height * 0.35), top, col, thick * 0.8, false)
	for k in range(5):
		var a: float = -PI * 0.92 + float(k) * PI * 0.21
		var tip: Vector2 = top + Vector2(cos(a), sin(a)) * height * 0.34
		draw_arc(top.lerp(tip, 0.5), height * 0.17, a - 0.9, a + 0.4, 8, col, thick * 0.65, false)


func _draw_loading_screen(_pal: Dictionary) -> void:
	var sw: float = size.x
	var sh: float = size.y
	if sw <= 1.0 or sh <= 1.0:
		return
	var now: float = _now_t()
	var top_c: Color = Color("#0B4F8A")
	var mid_c: Color = Color("#1273B8")
	var bot_c: Color = Color("#1EA3E0")
	# Многослойный градиент моря: #0B4F8A -> #1273B8 -> #1EA3E0.
	var bands: int = 48
	var band_h: float = sh / float(bands)
	for i in range(bands):
		var f: float = (float(i) + 0.5) / float(bands)
		var c: Color = top_c.lerp(mid_c, f * 2.0) if f < 0.5 else mid_c.lerp(bot_c, (f - 0.5) * 2.0)
		draw_rect(Rect2(0.0, float(i) * band_h, sw, band_h + 1.0), c)
	# Мягкие диагональные лучи сверху (без новых массивов: один буфер на 4 точки).
	if _loading_quad_pts.size() != 4:
		_loading_quad_pts.resize(4)
	for k in range(5):
		var fk: float = float(k)
		var top_x: float = sw * (0.08 + fk * 0.21) + sin(now * 0.22 + fk * 1.3) * 14.0
		var slant: float = sw * 0.14
		var w_top: float = 26.0 + fk * 6.0
		var w_bot: float = 150.0 + fk * 24.0
		var ray_col: Color = Color(0.76, 0.93, 1.0, 0.052 + 0.012 * sin(now * 0.7 + fk))
		_loading_quad_pts[0] = Vector2(top_x - w_top * 0.5, -8.0)
		_loading_quad_pts[1] = Vector2(top_x + w_top * 0.5, -8.0)
		_loading_quad_pts[2] = Vector2(top_x + slant + w_bot * 0.5, sh * 0.74)
		_loading_quad_pts[3] = Vector2(top_x + slant - w_bot * 0.5, sh * 0.74)
		draw_colored_polygon(_loading_quad_pts, ray_col)
	# Плывущая линия горизонта с мягким свечением.
	var horizon_y: float = sh * 0.70 + sin(now * 0.55) * 9.0 + sin(now * 0.21 + 1.1) * 4.0
	var hglow: Color = Color(0.88, 0.97, 1.0, 0.10)
	draw_line(Vector2(0.0, horizon_y), Vector2(sw, horizon_y), hglow, 10.0, false)
	draw_line(Vector2(0.0, horizon_y), Vector2(sw, horizon_y), Color(0.94, 0.99, 1.0, 0.26), 2.0, false)
	draw_line(Vector2(0.0, horizon_y - 3.5), Vector2(sw, horizon_y - 3.5), Color(0.84, 0.96, 1.0, 0.08), 1.5, false)
	# Волны внизу: четыре лёгких плывущих штриха в предвыделенном буфере.
	if _loading_wave_pts.size() != 41:
		_loading_wave_pts.resize(41)
	for wv in range(4):
		var wy: float = sh * (0.82 + float(wv) * 0.036) + sin(now * 0.5 + float(wv) * 1.2) * 3.0
		for i in range(41):
			var tx: float = sw * float(i) / 40.0
			var amp: float = 4.0 + float(wv) * 1.4
			_loading_wave_pts[i] = Vector2(tx, wy + sin(tx * 0.011 + float(wv) * 1.7 + now * (0.75 + float(wv) * 0.12)) * amp)
		var wcol: Color = Color(0.92, 0.98, 1.0, 0.30 - float(wv) * 0.05)
		draw_polyline(_loading_wave_pts, wcol, 2.0, false)
	# Крупный логотип с мягким появлением (alpha + лёгкий масштаб).
	if not _logo_checked:
		_logo_checked = true
		if ResourceLoader.exists("res://assets/logo.png"):
			_logo_tex = load("res://assets/logo.png") as Texture2D
	var appear: float = clampf(loading_t / 0.32, 0.0, 1.0)
	var appear_e: float = appear * appear * (3.0 - 2.0 * appear)
	var logo_s: float = clampf(minf(sw * 0.36, sh * 0.46), 220.0, 430.0)
	var logo_c: Vector2 = Vector2(sw * 0.5, sh * 0.36 + sin(now * 1.1) * 5.0)
	if _logo_tex != null:
		var ls: float = logo_s * (0.90 + 0.10 * appear_e)
		draw_texture_rect(_logo_tex, Rect2(logo_c - Vector2(ls, ls) * 0.5, Vector2(ls, ls)), false, Color(1.0, 1.0, 1.0, appear_e))
	elif appear_e > 0.01:
		_draw_logo(logo_c, logo_s)
	# Чёрная капсула прогресса снизу с бирюзовым заполнением #7CE8FF.
	if _loading_cap_sb == null:
		_loading_cap_sb = StyleBoxFlat.new()
		_loading_cap_sb.bg_color = Color("#0A0B0E")
		_loading_cap_sb.set_corner_radius_all(16)
		_loading_cap_sb.set_border_width_all(0)
		_loading_cap_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
		_loading_cap_sb.shadow_size = 8
		_loading_cap_sb.shadow_offset = Vector2(0.0, 4.0)
		_loading_fill_sb = StyleBoxFlat.new()
		_loading_fill_sb.bg_color = Color("#7CE8FF")
		_loading_fill_sb.set_corner_radius_all(12)
		_loading_fill_sb.set_border_width_all(0)
	var cap_w: float = minf(sw * 0.62, 620.0)
	var cap_h: float = 28.0
	var cap_r: Rect2 = Rect2((sw - cap_w) * 0.5, sh - 86.0, cap_w, cap_h)
	draw_style_box(_loading_cap_sb, cap_r)
	var lt: float = clampf(loading_t, 0.0, 1.0)
	# Плавное заполнение без рывков: smoothstep по прогрессу.
	var eased: float = lt * lt * (3.0 - 2.0 * lt)
	var inner_w: float = cap_w - 10.0
	var fill_w: float = inner_w * eased
	if fill_w > 1.0:
		draw_style_box(_loading_fill_sb, Rect2(cap_r.position.x + 5.0, cap_r.position.y + 5.0, maxf(4.0, fill_w), cap_h - 10.0))
	var text_c: Color = Color("#F5F7FA")
	var soft: Color = Color(0.96, 0.98, 1.0, 0.82)
	var step_i: int = clampi(int(floor(lt * 3.0)) + 1, 1, 3)
	var step_txt: String = "Подготовка островов"
	if step_i == 2:
		step_txt = "Наполнение морей и ветра"
	elif step_i >= 3:
		step_txt = "Почти готово"
	var info_y: float = cap_r.position.y - 22.0
	_label(Vector2(cap_r.position.x, info_y), "Шаг %d/3 · %s" % [step_i, step_txt], 15, soft)
	var pct_txt: String = "%d%%" % int(round(lt * 100.0))
	_label(Vector2(cap_r.end.x, info_y), pct_txt, 15, Color("#7CE8FF"), HORIZONTAL_ALIGNMENT_RIGHT)
	_label(Vector2(sw * 0.5, sh - 24.0), "Sable Fruits · море уже близко", 12, soft, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# Настройки: PvP, онлайн-комнаты и аккаунт
# ---------------------------------------------------------------------------

func _modal_settings(panel: Rect2, pal: Dictionary) -> void:
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var azure: Color = pal["azure"] as Color
	var nested: Color = pal["nested"] as Color
	_modal_header(panel, "Настройки", "PvP, общий мир и аккаунт", pal, true)
	var x: float = panel.position.x + 28.0
	var w: float = panel.size.x - 56.0
	var net: NetManager = game.net
	# --- PvP и рейтинг ---
	var pvp_r: Rect2 = Rect2(x, panel.position.y + 86.0, w, 142.0)
	_card(pvp_r, nested, 22)
	_label(Vector2(pvp_r.position.x + 20.0, pvp_r.position.y + 30.0), "PvP и рейтинг", 17, text)
	var status_txt: String = "Локальный режим · 3 соперника «Охотник морей»"
	var pvp_btn_txt: String = "Включить PvP"
	var pvp_on: bool = false
	var pvp_count: bool = false
	if net != null:
		status_txt = "PvP: %s" % net.player_pvp_status_text()
		pvp_on = net.player_pvp_active
		pvp_count = net.player_pvp_countdown > 0.0
		pvp_btn_txt = "Отменить отсчёт" if pvp_count else ("Выключить PvP" if pvp_on else "Включить PvP")
		_label(Vector2(pvp_r.position.x + 20.0, pvp_r.position.y + 54.0), status_txt + " · " + net.player_rank_title(), 13, text)
		_label(Vector2(pvp_r.position.x + 20.0, pvp_r.position.y + 76.0), "Баунти: %d (%s) · Честь: %d (%s)" % [net.bounty, net.bounty_rank(net.bounty), net.honor, net.honor_rank(net.honor)], 12, muted)
		_label(Vector2(pvp_r.position.x + 20.0, pvp_r.position.y + 98.0), "Пассивный бонус: +%d%% · Победы: %d/%d · В бою: %s" % [net.pvp_bonus_percent(), net.duel_wins, net.duel_total, "да" if net.in_combat() else "нет"], 12, azure)
		_label(Vector2(pvp_r.position.x + 20.0, pvp_r.position.y + 120.0), "Урон в PvP — только при активном PvP у обоих вне мирной зоны.", 11, muted)
	else:
		_label(Vector2(pvp_r.position.x + 20.0, pvp_r.position.y + 54.0), status_txt, 13, muted)
	var pvp_btn: Rect2 = Rect2(pvp_r.end.x - 196.0, pvp_r.position.y + 20.0, 176.0, 42.0)
	_btn(pvp_btn, "pvp_toggle", pvp_btn_txt, "danger" if pvp_on else "primary", pal, {}, 14)
	# --- Общий мир Первого моря (без комнат) ---
	var on_r: Rect2 = Rect2(x, pvp_r.end.y + 14.0, w, 142.0)
	_card(on_r, nested, 22)
	_label(Vector2(on_r.position.x + 20.0, on_r.position.y + 30.0), "Общий мир Первого моря", 17, text)
	var on_status: String = "Локальный режим · рядом NPC-соперники «Охотник морей»"
	if net != null:
		if net.online:
			var players_n: int = net.remote_players.size() + 1
			on_status = "В сети · игроков в мире: %d" % players_n
		elif net.world_connecting:
			on_status = "Подключение к общему миру..."
	_label(Vector2(on_r.position.x + 20.0, on_r.position.y + 56.0), _fit_text(on_status, 13, w - 40.0), 13, azure if (net != null and net.online) else text)
	_label(Vector2(on_r.position.x + 20.0, on_r.position.y + 80.0), "Кнопка «Играть» сразу переносит в единое море — без комнат и выбора серверов.", 11, muted)
	var fac_now: String = _faction_ui_name(game.player.faction if game.player != null else "")
	_label(Vector2(on_r.position.x + 20.0, on_r.position.y + 102.0), "Фракция: %s · смена — только у Вербовщика флота на острове." % fac_now, 11, muted)
	_label(Vector2(on_r.position.x + 20.0, on_r.position.y + 124.0), "Баунти растёт у Пиратов, Честь — у Моряков; накопления не сгорают.", 11, muted)
	# --- Аккаунт ---
	var acc_r: Rect2 = Rect2(x, on_r.end.y + 14.0, w, panel.end.y - 22.0 - (on_r.end.y + 14.0))
	if acc_r.size.y >= 60.0:
		_card(acc_r, nested, 22)
		var nick: String = game.accounts.active_nick() if game.accounts != null else "Гость"
		var uname: String = ("@" + game.accounts.active_username()) if game.accounts != null and game.accounts.is_logged_in() else "без аккаунта"
		_label(Vector2(acc_r.position.x + 20.0, acc_r.position.y + 30.0), "Аккаунт", 17, text)
		_label(Vector2(acc_r.position.x + 20.0, acc_r.position.y + 54.0), "%s · %s" % [nick, uname], 13, muted)
		var sw_btn: Rect2 = Rect2(acc_r.end.x - 206.0, acc_r.position.y + maxf(14.0, (acc_r.size.y - 42.0) * 0.5), 186.0, 42.0)
		_btn(sw_btn, "menu_switch", "Сменить аккаунт", "secondary", pal, {}, 13)


# ---------------------------------------------------------------------------
# HUD: стартовая карточка фракции, плашка острова, PvP, чат
# ---------------------------------------------------------------------------

func _faction_ui_name(fac: String) -> String:
	if fac == "Пират":
		return "Пираты"
	if fac == "Дозорный":
		return "Моряки"
	return "фракция не выбрана"


func _nearest_island_label() -> String:
	if game == null or game.player == null:
		return ""
	var iid: String = "start"
	if game.has_method("_nearest_island_id"):
		iid = String(game._nearest_island_id(game.player.global_position))
	var isl: Dictionary = WorldData.island_by_id(iid)
	if isl.is_empty():
		return ""
	var nm: String = String(isl.get("name", "Остров"))
	var sep_i: int = nm.find(" · ")
	if sep_i > 0:
		nm = nm.substr(0, sep_i)
	return "%s · Lv. %d–%d" % [nm, int(isl.get("level_min", 1)), int(isl.get("level_max", 1))]


func _draw_island_plate(pal: Dictionary) -> void:
	if game == null or game.player == null:
		return
	var sw: float = size.x
	var plate: Rect2 = Rect2(sw - 196.0, 132.0, 180.0, 40.0)
	_card(plate, Color(0.04, 0.045, 0.058, 0.86), 12)
	var txt: String = _nearest_island_label()
	_label(Vector2(plate.position.x + 10.0, plate.position.y + 25.0), _fit_text(txt, 11, 160.0), 11, pal["text"] as Color)


func _draw_faction_prompt(pal: Dictionary, interactive: bool) -> void:
	if game == null or game.player == null:
		return
	var sw: float = size.x
	var w: float = minf(488.0, sw - 32.0)
	var h: float = 104.0
	var rect: Rect2 = Rect2((sw - w) * 0.5, 104.0, w, h)
	_card(rect, Color(0.039, 0.043, 0.055, 0.94), 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 10, Vector2(0.0, 5.0))
	_label(Vector2(rect.position.x + 20.0, rect.position.y + 28.0), "Выберите фракцию", 16, pal["text"] as Color)
	_label(Vector2(rect.position.x + 20.0, rect.position.y + 46.0), "Пираты — растёт Баунти · Моряки — растёт Честь", 11, pal["muted"] as Color)
	var gap: float = 10.0
	var bw: float = (rect.size.x - 40.0 - gap) * 0.5
	var by: float = rect.end.y - 44.0
	var bh: float = 36.0
	var pr: Rect2 = Rect2(rect.position.x + 20.0, by, bw, bh)
	var nr: Rect2 = Rect2(rect.position.x + 20.0 + bw + gap, by, bw, bh)
	_btn(pr, "faction_pirate", "Пираты · растёт Баунти", "primary", pal, {}, 12)
	_btn(nr, "faction_navy", "Моряки · растёт Честь", "secondary", pal, {}, 12)


func _draw_pvp_widgets(pal: Dictionary, interactive: bool) -> void:
	if game == null or game.net == null or game.player == null:
		return
	var net: NetManager = game.net
	var sw: float = size.x
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var azure: Color = pal["azure"] as Color
	var shadow: Color = pal["shadow"] as Color
	# Пилюля PvP с 5-секундным отсчётом.
	var pill: Rect2 = Rect2(sw - 168.0, 14.0, 152.0, 40.0)
	var ps: float = _press_scale("pvp_toggle")
	_begin_scale(pill.get_center(), ps)
	var bg: Color = pal["active"] as Color
	var fg: Color = text
	var label_txt: String = "PvP"
	if net.player_pvp_active:
		bg = Color("#3A171B")
		fg = Color("#FFD6D6")
		label_txt = "PvP · бой"
	elif net.player_pvp_countdown > 0.0:
		bg = Color("#3A2E14")
		fg = Color("#FFD36E")
		label_txt = net.player_pvp_status_text()
	_card(pill, bg, 22, Color(0.0, 0.0, 0.0, 0.0), 0, shadow, 6, Vector2(0.0, 3.0))
	draw_circle(Vector2(pill.position.x + 20.0, pill.get_center().y), 5.0, fg)
	_label(Vector2(pill.position.x + 32.0, pill.get_center().y + 5.0), _fit_text(label_txt, 13, pill.size.x - 42.0), 13, fg)
	_end_scale()
	if interactive:
		_push_region("pvp_toggle", pill)
	# Плашка звания под ником.
	var plate: Rect2 = Rect2(sw - 196.0, 62.0, 180.0, 64.0)
	_card(plate, Color(0.04, 0.045, 0.058, 0.86), 12)
	_label(Vector2(plate.position.x + 12.0, plate.position.y + 18.0), _fit_text(net.player_rank_title(), 12, 156.0), 12, text)
	_label(Vector2(plate.position.x + 12.0, plate.position.y + 35.0), "Баунти %d · Честь %d" % [net.bounty, net.honor], 10, muted)
	_label(Vector2(plate.position.x + 12.0, plate.position.y + 52.0), "+%d%% PvP · Победы %d/%d" % [net.pvp_bonus_percent(), net.duel_wins, net.duel_total], 10, azure)
	# Плашка «В бою — ... под угрозой».
	var banner: String = net.combat_banner_text()
	if banner != "":
		var bw: float = minf(sw - 32.0, _tw(banner, 14) + 52.0)
		var br: Rect2 = Rect2((sw - bw) * 0.5, 14.0, bw, 34.0)
		_card(br, Color("#3A171B"), 17, Color(0.0, 0.0, 0.0, 0.0), 0, shadow, 6, Vector2(0.0, 3.0))
		draw_circle(Vector2(br.position.x + 18.0, br.get_center().y), 5.0, pal["danger"] as Color)
		_label(Vector2(br.position.x + 30.0, br.get_center().y + 5.0), _fit_text(banner, 14, br.size.x - 42.0), 14, Color("#FFD6D6"))


func _draw_chat(pal: Dictionary, interactive: bool) -> void:
	if game == null or game.net == null:
		return
	var net: NetManager = game.net
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var azure: Color = pal["azure"] as Color
	var x: float = 202.0
	var y: float = 12.0
	if not chat_open:
		# Свёрнутый вид: 2 затухающие строки.
		var rect: Rect2 = Rect2(x, y, 312.0, 78.0)
		_card(rect, Color(0.04, 0.045, 0.058, 0.78), 12)
		_label(Vector2(x + 12.0, y + 19.0), "Чат", 11, muted)
		var toggle_r: Rect2 = Rect2(rect.end.x - 40.0, y + 5.0, 32.0, 20.0)
		_card(toggle_r, pal["active"] as Color, 8)
		_label_rect(toggle_r, "▲", 10, azure, HORIZONTAL_ALIGNMENT_CENTER)
		if interactive:
			_push_region("chat_toggle", toggle_r)
		var shown: int = 0
		var lines: Array[Dictionary] = net.chat_lines
		for i in range(lines.size() - 1, -1, -1):
			if shown >= 2:
				break
			var ln: Dictionary = lines[i]
			var age: float = net.time - float(ln.get("born", 0.0))
			var alpha: float = clampf(1.0 - (age - 3.0) / 3.5, 0.0, 1.0)
			if alpha <= 0.02:
				continue
			var col: Color = text
			col.a = alpha
			var line_txt: String = "%s: %s" % [String(ln.get("sender", "")), String(ln.get("text", ""))]
			_label(Vector2(x + 12.0, y + 39.0 + float(shown) * 18.0), _fit_text(line_txt, 12, rect.size.x - 24.0), 12, col)
			shown += 1
		if shown == 0:
			_label(Vector2(x + 12.0, y + 42.0), "Тихо · нажмите ▲, чтобы открыть", 11, muted)
		return
	# Развёрнутый вид: вкладки «Общий», рейтинг «Баунти»/«Честь», быстрые фразы и ввод.
	var rect2: Rect2 = Rect2(x, y, 344.0, 296.0)
	_card(rect2, Color(0.03, 0.035, 0.048, 0.94), 12, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 8, Vector2(0.0, 4.0))
	var tx: float = x + 10.0
	var tabs: Array = [["general", "Общий"], ["bounty", "Баунти"], ["honor", "Честь"]]
	for td in tabs:
		var tab_id: String = String(td[0])
		var tab_lbl: String = String(td[1])
		var tw_tab: float = _tw(tab_lbl, 12) + 20.0
		var tr: Rect2 = Rect2(tx, y + 8.0, tw_tab, 28.0)
		var on_t: bool = chat_tab == tab_id
		_card(tr, pal["accent"] as Color if on_t else pal["active"] as Color, 12)
		_label_rect(tr, tab_lbl, 12, pal["on_accent"] as Color if on_t else text, HORIZONTAL_ALIGNMENT_CENTER)
		if interactive:
			_push_region("chat_tab_" + tab_id, tr)
		tx += tw_tab + 6.0
	var collapse_r: Rect2 = Rect2(rect2.end.x - 38.0, y + 8.0, 28.0, 28.0)
	_card(collapse_r, pal["active"] as Color, 12)
	_label_rect(collapse_r, "▼", 10, azure, HORIZONTAL_ALIGNMENT_CENTER)
	if interactive:
		_push_region("chat_toggle", collapse_r)
	if chat_tab == "general":
		var lines2: Array[Dictionary] = net.chat_lines
		var start_i: int = maxi(0, lines2.size() - 7)
		var yy0: float = y + 56.0
		for i in range(start_i, lines2.size()):
			var ln2: Dictionary = lines2[i]
			var t2: String = "%s: %s" % [String(ln2.get("sender", "")), String(ln2.get("text", ""))]
			var col2: Color = text if i == lines2.size() - 1 else muted
			_label(Vector2(x + 12.0, yy0), _fit_text(t2, 12, rect2.size.x - 24.0), 12, col2)
			yy0 += 18.0
		if lines2.is_empty():
			_label(Vector2(x + 12.0, y + 58.0), "Пока тихо. Напишите первым!", 12, muted)
		# Быстрые фразы.
		var qps: Array[String] = net.quick_phrases()
		var qx: float = x + 10.0
		var qy: float = y + 188.0
		for qi in range(qps.size()):
			var qw: float = _tw(qps[qi], 11) + 18.0
			if qx + qw > rect2.end.x - 8.0:
				qx = x + 10.0
				qy += 32.0
			var qr: Rect2 = Rect2(qx, qy, qw, 26.0)
			_card(qr, pal["active"] as Color, 12)
			_label_rect(qr, qps[qi], 11, text, HORIZONTAL_ALIGNMENT_CENTER)
			if interactive:
				_push_region("chat_quick_%d" % qi, qr)
			qx += qw + 5.0
		# Поле ввода и отправка.
		var in_r: Rect2 = Rect2(x + 10.0, rect2.end.y - 42.0, rect2.size.x - 62.0, 34.0)
		_card(in_r, pal["active"] as Color if chat_focus else pal["nested"] as Color, 8)
		var in_txt: String = chat_input if chat_input != "" else "Сообщение..."
		_label(Vector2(in_r.position.x + 10.0, in_r.position.y + 22.0), _fit_text(in_txt, 12, in_r.size.x - 20.0), 12, text if chat_input != "" else muted)
		if chat_focus:
			var cw_t: float = minf(_tw(chat_input, 12), in_r.size.x - 22.0)
			draw_line(Vector2(in_r.position.x + 11.0 + cw_t, in_r.position.y + 9.0), Vector2(in_r.position.x + 11.0 + cw_t, in_r.position.y + 26.0), azure, 2.0)
		if interactive:
			_push_region("chat_focus", in_r)
		var send_r: Rect2 = Rect2(rect2.end.x - 46.0, rect2.end.y - 42.0, 36.0, 34.0)
		_btn(send_r, "chat_send", "→", "primary", pal, {}, 15)
	else:
		# Рейтинг «Баунти» / «Честь».
		var entries: Array[Dictionary] = net.rating_entries(chat_tab)
		var ey: float = y + 66.0
		for ei_e in range(mini(5, entries.size())):
			var en: Dictionary = entries[ei_e]
			var er: Rect2 = Rect2(x + 10.0, ey - 14.0, rect2.size.x - 20.0, 38.0)
			var is_me: bool = bool(en.get("is_player", false))
			if is_me:
				_card(er, pal["active"] as Color, 8)
			var nm: String = "%d. %s" % [ei_e + 1, String(en.get("name", "Игрок"))]
			_label(Vector2(er.position.x + 8.0, ey), _fit_text(nm, 12, 190.0), 12, azure if is_me else text)
			_label(Vector2(er.end.x - 8.0, ey + 2.0), "%d" % int(en.get("value", 0)), 13, text, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(Vector2(er.position.x + 8.0, ey + 15.0), _fit_text(String(en.get("title", "")), 10, 240.0), 10, muted)
			ey += 42.0




