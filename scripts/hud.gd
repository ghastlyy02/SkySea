class_name GameHud
extends Control

## Полностью процедурный HUD Tyan Fruits: статус, компас, джойстик, боевые кнопки,
## тосты и все модальные окна (выбор героини, персонаж, плоды, техники, лодки,
## учитель, крутильщик плодов, портал, оружейник, магазин плодов, квесты).

const MOUSE_POINTER := 1000
const HUD_STATE_CHECK_INTERVAL := 0.1
const FRUIT_PAGE_SIZE := 6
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
var _last_state_sig: String = ""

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

# --- Визуальные таймеры ---
var press_timers: Dictionary = {}
var toasts: Array[Dictionary] = []
var hot_regions: Array[Dictionary] = []
var _logo_tex: Texture2D = null
var _logo_checked: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)
	queue_redraw()


func bind_game(main_ref: SkySeaMain) -> void:
	game = main_ref
	fruit_page = 0
	_last_state_sig = ""
	queue_redraw()


# ---------------------------------------------------------------------------
# Публичный API для main / player
# ---------------------------------------------------------------------------

func open_modal(kind: String, island_id: String = "", npc_name: String = "") -> void:
	if kind == "":
		close_modal()
		return
	modal_kind = kind
	modal_island = island_id
	modal_npc = npc_name
	fruit_page = 0
	spin_state = "idle"
	spin_t = 0.0
	spin_result = {}
	land_t = 1.0
	_reset_pointers()
	queue_redraw()


func open_npc_modal(role: String, island_id: String, npc_name: String) -> void:
	match role:
		"boat":
			open_modal("boat_shop", island_id, npc_name)
		"fruit_spinner":
			open_modal("spinner", island_id, npc_name)
		"technique_teacher":
			open_modal("teacher", island_id, npc_name)
		"weapon_merchant":
			open_modal("weapon", island_id, npc_name)
		"fruit_merchant":
			open_modal("fruit_shop", island_id, npc_name)
		_:
			open_modal("quest", island_id, npc_name)


func close_modal() -> void:
	modal_kind = ""
	modal_island = ""
	modal_npc = ""
	spin_state = "idle"
	spin_t = 0.0
	spin_result = {}
	land_t = 1.0
	_reset_pointers()
	queue_redraw()


func is_modal_open() -> bool:
	return modal_kind != ""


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


func _pointer_down(index: int, pos: Vector2) -> void:
	if pointers.has(index):
		return
	if modal_kind != "":
		var hit_modal: Dictionary = _hit_region(pos)
		if not hit_modal.is_empty():
			pointers[index] = {"pos": pos, "joy": false}
			_trigger(hit_modal)
		return
	if game == null or not game.game_started:
		return
	var hit: Dictionary = _hit_region(pos)
	if not hit.is_empty():
		pointers[index] = {"pos": pos, "joy": false}
		_trigger(hit)
		return
	if _joy_zone().has_point(pos):
		pointers[index] = {"pos": pos, "joy": true}
		joy_pointer = index
		joy_knob = Vector2.ZERO
		joy_vector = Vector2.ZERO
		_update_joy(pos)
	queue_redraw()


func _pointer_move(index: int, pos: Vector2) -> void:
	if not pointers.has(index):
		return
	var p: Dictionary = pointers[index] as Dictionary
	p["pos"] = pos
	pointers[index] = p
	if bool(p.get("joy", false)) and index == joy_pointer:
		_update_joy(pos)
	queue_redraw()


func _pointer_up(index: int) -> void:
	if not pointers.has(index):
		return
	var p: Dictionary = pointers[index] as Dictionary
	if bool(p.get("joy", false)) and index == joy_pointer:
		joy_pointer = -1
		joy_vector = Vector2.ZERO
		joy_knob = Vector2.ZERO
	pointers.erase(index)
	queue_redraw()


func _reset_pointers() -> void:
	pointers.clear()
	joy_pointer = -1
	joy_vector = Vector2.ZERO
	joy_knob = Vector2.ZERO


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
	queue_redraw()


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
		close_modal()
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
	match id:
		"attack":
			if p != null and not game.is_modal_open():
				p.attack()
		"jump":
			if p != null and not game.is_modal_open():
				p.try_jump()
		"dash":
			if p != null and not game.is_modal_open():
				p.try_dash()
		"skill_0":
			_use_skill_slot(0)
		"skill_1":
			_use_skill_slot(1)
		"skill_2":
			_use_skill_slot(2)
		"interact":
			game.try_interact()
		"open_character":
			open_modal("character")
		"open_fruits":
			open_modal("fruits")
		"open_techniques":
			open_modal("techniques")
		"open_quest":
			open_modal("quest", game.quest_island_for_player(), "")
		"hero_izumi":
			if modal_kind == "character":
				game.switch_hero("izumi")
			else:
				game.choose_hero("izumi")
		"hero_akari":
			if modal_kind == "character":
				game.switch_hero("akari")
			else:
				game.choose_hero("akari")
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
	if game.is_modal_open() or game.player == null:
		return
	game.player.use_skill(slot)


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
		p.fruit_inventory.append(fid)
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
	# HUD и компас обновляются по таймеру 10 Гц, а не каждый кадр.
	_tick_accum += delta
	if _tick_accum < HUD_STATE_CHECK_INTERVAL:
		return
	delta = _tick_accum
	_tick_accum = 0.0
	var need_redraw: bool = false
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
	if modal_kind == "spinner":
		need_redraw = true
		if spin_state == "spinning" or (spin_state == "result" and land_t < 1.0):
			_update_spinner(delta)
	_state_check_timer -= delta
	if _state_check_timer <= 0.0:
		_state_check_timer = HUD_STATE_CHECK_INTERVAL
		var sig: String = _hud_state_signature()
		if sig != _last_state_sig:
			_last_state_sig = sig
			need_redraw = true
	if need_redraw:
		queue_redraw()


func _hud_state_signature() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(modal_kind)
	parts.append(modal_island)
	parts.append(modal_npc)
	parts.append(str(fruit_page))
	parts.append(spin_state)
	parts.append(str(spin_result.get("id", "")))
	parts.append(str(joy_pointer != -1))
	if game != null:
		parts.append(str(game.game_started))
		parts.append(game.interaction_hint)
		parts.append(game.compass_island_id)
		parts.append(game.active_quest_id)
		parts.append(game.active_quest_island)
		parts.append(str(game.quest_progress))
		parts.append(str(game.quest_target))
		parts.append(str(game.completed_quests))
		var p: Player = game.player
		if p != null:
			parts.append(str(p.level))
			parts.append(str(int(ceil(p.hp))))
			parts.append(str(int(round(p.max_hp))))
			parts.append(str(p.coins))
			parts.append(str(int(p.xp)))
			parts.append(str(p.xp_to_next()))
			parts.append(p.faction)
			parts.append(p.selected_hero)
			parts.append(str(p.stat_points))
			parts.append(str(p.stats))
			parts.append(p.current_fruit)
			parts.append(str(p.fruit_mastery))
			parts.append(str(p.fruit_inventory))
			parts.append(str(p.owned_boats))
			parts.append(str(p.active_boat_type))
			parts.append(str(p.techniques))
			parts.append(str(p.aura_active))
			parts.append(str(p.instinct_active))
			parts.append(str(p.weapon_level))
			parts.append(p.active_quest)
			parts.append(str(p.in_boat))
			parts.append(str(p.dodge_charges))
			parts.append(str(p.skill_cd))
			# Квантованная позиция и компас: обновляем при движении, без ежекадровой перерисовки.
			var pp: Vector2 = p.global_position
			parts.append(str(int(round(pp.x / 8.0))))
			parts.append(str(int(round(pp.y / 8.0))))
			var ci: Dictionary = _compass_info()
			parts.append(str(ci.get("island_id", "")))
			parts.append(str(int(round(float(ci.get("dist", 0.0)) / 16.0))))
			var cd: Vector2 = ci.get("dir", Vector2.ZERO) as Vector2
			parts.append(str(int(round(cd.x * 8.0))))
			parts.append(str(int(round(cd.y * 8.0))))
			parts.append(str(p.dead))
	return "|".join(parts)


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
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	if shadow_size > 0:
		sb.shadow_color = shadow
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_off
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


func _ellipse(center: Vector2, rx: float, ry: float, color: Color, steps: int = 20) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(steps):
		var a: float = TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


# ---------------------------------------------------------------------------
# Отрисовка: корень
# ---------------------------------------------------------------------------

func _draw() -> void:
	hot_regions.clear()
	if game == null:
		return
	var pal: Dictionary = _pal()
	var interactive: bool = modal_kind == ""
	_base_center = Vector2.ZERO
	_base_scale = 1.0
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
	var active: Color = pal["active"] as Color
	var accent: Color = pal["accent"] as Color
	var shadow: Color = pal["shadow"] as Color
	var started: bool = game.game_started

	# --- Карточка статуса (14, 12, 342, 92) ---
	var status_rect: Rect2 = Rect2(14.0, 12.0, 342.0, 92.0)
	_card(status_rect, card, 22, active, 0, shadow, 6, Vector2(0.0, 3.0))
	var fcol: Color = p.hero_accent_color() if p.faction != "" else Color("#8DA4BA")
	var av: Vector2 = Vector2(54.0, 58.0)
	draw_circle(av, 28.0, fcol)
	draw_circle(av + Vector2(-7.0, -8.0), 9.0, fcol.lightened(0.32))
	var fl: String = "?"
	if p.faction != "":
		fl = Player.hero_display_name(p.selected_hero).substr(0, 1)
	_label(Vector2(av.x, av.y + 8.0), fl, 22, Color(1.0, 1.0, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	var fac_name: String = "Героиня не выбрана"
	if p.faction != "":
		fac_name = "%s · %s" % [Player.hero_display_name(p.selected_hero), p.faction]
	_label(Vector2(94.0, 37.0), _fit_text("Lv.%d · %s" % [p.level, fac_name], 15, 180.0), 15, text)
	# Монеты
	var coin_txt: String = _fmt(p.coins)
	var coin_col: Color = Color("#C98A12")
	_label(Vector2(346.0, 37.0), coin_txt, 14, coin_col, HORIZONTAL_ALIGNMENT_RIGHT)
	var cw: float = _tw(coin_txt, 14)
	var coin_c: Vector2 = Vector2(346.0 - cw - 12.0, 32.0)
	draw_circle(coin_c, 7.0, Color("#F2C14E"))
	draw_arc(coin_c, 7.0, 0.0, TAU, 20, Color("#B57A14"), 1.6, true)
	draw_circle(coin_c, 2.5, Color("#FFF1B8"))
	# Здоровье
	var hp_ratio: float = clampf(p.hp / maxf(p.max_hp, 1.0), 0.0, 1.0)
	var hp_bar: Rect2 = Rect2(94.0, 44.0, 170.0, 14.0)
	_card(hp_bar, active, 7)
	var hp_col: Color = pal["good"] as Color
	if hp_ratio <= 0.3:
		hp_col = pal["danger"] as Color
	if hp_ratio > 0.0:
		var fill_w: float = maxf(14.0, hp_bar.size.x * hp_ratio)
		_card(Rect2(hp_bar.position.x, hp_bar.position.y, minf(fill_w, hp_bar.size.x), hp_bar.size.y), hp_col, 7)
	_label(Vector2(346.0, 56.0), _fit_text("%d / %d" % [int(ceil(p.hp)), int(round(p.max_hp))], 11, 74.0), 11, muted, HORIZONTAL_ALIGNMENT_RIGHT)
	# Опыт
	var xp_need: float = maxf(p.xp_to_next(), 1.0)
	var xp_ratio: float = clampf(p.xp / xp_need, 0.0, 1.0)
	var xp_bar: Rect2 = Rect2(94.0, 65.0, 252.0, 9.0)
	_card(xp_bar, active, 5)
	if xp_ratio > 0.0:
		var xpw: float = maxf(9.0, xp_bar.size.x * xp_ratio)
		_card(Rect2(xp_bar.position.x, xp_bar.position.y, minf(xpw, xp_bar.size.x), xp_bar.size.y), pal["xp"] as Color, 5)
	# Нижняя строка: меч и плод
	_label(Vector2(94.0, 93.0), "Меч +%d" % p.weapon_level, 11, muted)
	var fruit_label: String = "Плод: нет"
	if p.has_fruit():
		fruit_label = "Плод: %s" % FruitData.fruit_name(p.current_fruit)
	_label(Vector2(176.0, 93.0), _fit_text(fruit_label, 11, 170.0), 11, muted)

	# --- Активные эффекты ---
	_draw_buff_chips(pal, Vector2(14.0, 112.0))

	# --- Меню ---
	var menu_y: float = 16.0
	var menu_h: float = 40.0
	var mx: float = 370.0
	var menu_interactive: bool = interactive and started
	_draw_menu_button(mx, menu_y, 98.0, menu_h, "open_character", "Персонаж", pal, menu_interactive, p.stat_points > 0, Color("#F2C14E"))
	mx += 98.0 + 8.0
	_draw_menu_button(mx, menu_y, 82.0, menu_h, "open_fruits", "Плоды", pal, menu_interactive, p.fruit_inventory.size() > 0, accent)
	mx += 82.0 + 8.0
	_draw_menu_button(mx, menu_y, 94.0, menu_h, "open_techniques", "Техники", pal, menu_interactive, p.aura_active or p.instinct_active, Color("#B08CFF"))
	mx += 94.0 + 8.0
	var qdot: Color = Color(0.0, 0.0, 0.0, 0.0)
	if game.active_quest_id != "":
		if game.quest_progress >= maxi(1, game.quest_target):
			qdot = Color("#C98A12")
		else:
			qdot = accent
	_draw_menu_button(mx, menu_y, 84.0, menu_h, "open_quest", "Квест", pal, menu_interactive, qdot.a > 0.0, qdot)

	# --- Компас ---
	_draw_compass(pal)

	if not started:
		return

	# --- Джойстик ---
	_draw_joystick(pal, interactive)

	# --- Кнопки действий ---
	var hint: String = game.interaction_hint if interactive else ""
	_draw_skill_button(sw - 448.0, sh - 280.0, 0, "Z", pal, interactive)
	_draw_skill_button(sw - 420.0, sh - 196.0, 1, "X", pal, interactive)
	_draw_skill_button(sw - 382.0, sh - 118.0, 2, "C", pal, interactive)
	_draw_action_button(sw - 196.0, sh - 224.0, 40.0, "interact", "interact", "Действие", pal, interactive and hint != "", hint != "")
	_draw_action_button(sw - 302.0, sh - 94.0, 36.0, "dash", "dash", "Рывок", pal, interactive)
	_draw_action_button(sw - 206.0, sh - 104.0, 40.0, "jump", "jump", "Прыжок", pal, interactive)
	_draw_action_button(sw - 96.0, sh - 100.0, 56.0, "attack", "attack", "Удар", pal, interactive)

	# --- Подсказка взаимодействия ---
	if hint != "":
		_draw_hint(pal, hint, Vector2(sw - 196.0, sh - 293.0))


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


func _draw_chip(_pal: Dictionary, pos: Vector2, text: String, col: Color) -> float:
	var fs: int = 12
	var cw: float = _tw(text, fs) + 24.0
	var rect: Rect2 = Rect2(pos.x, pos.y, cw, 26.0)
	var bg: Color = Color("#CBE6FF")
	var fg: Color = Color("#063B61")
	if col == Color("#B08CFF") or col == Color("#8CCBFF") or col == Color("#FFE680") or col == Color("#7DE2A8"):
		bg = Color("#CBE6FF")
		fg = Color("#063B61")
	_card(rect, bg, 13, Color(0.0, 0.0, 0.0, 0.0), 0, Color(0.06, 0.18, 0.29, 0.16), 3, Vector2(0.0, 2.0))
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
	var sw: float = size.x
	var center: Vector2 = Vector2(sw - 142.0, 58.0)
	var r: float = 38.0
	var card: Color = pal["card"] as Color
	var accent: Color = pal["accent"] as Color
	var muted: Color = pal["muted"] as Color
	var shadow: Color = pal["shadow"] as Color
	draw_circle(center + Vector2(0.0, 4.0), r, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.2))
	draw_circle(center, r, card)
	draw_arc(center, r - 1.0, 0.0, TAU, 48, pal["active"] as Color, 4.0, true)
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		var len_i: float = 7.0 if i % 4 == 0 else 3.5
		draw_line(center + Vector2(cos(a), sin(a)) * (r - 4.0 - len_i), center + Vector2(cos(a), sin(a)) * (r - 4.0), muted, 1.6, true)
	var info: Dictionary = _compass_info()
	var dir: Vector2 = info.get("dir", Vector2.ZERO) as Vector2
	if game.game_started and dir != Vector2.ZERO:
		var tip: Vector2 = center + dir * 23.0
		var tail: Vector2 = center - dir * 16.0
		var side: Vector2 = dir.orthogonal() * 7.5
		draw_colored_polygon(PackedVector2Array([tip, center + side, center - side]), accent)
		draw_colored_polygon(PackedVector2Array([tail, center + side, center - side]), muted)
		draw_circle(center, 4.5, card)
		draw_arc(center, 4.5, 0.0, TAU, 16, accent, 2.0, true)
		var dist_m: int = int(round(float(info.get("dist", 0.0)) * 0.25))
		var island_name: String = _fit_text(String(info.get("name", "")), 11, 168.0)
		var lv_min: int = int(info.get("level_min", 1))
		_label(Vector2(center.x, center.y + r + 17.0), "%s · Lv.%d+" % [island_name, lv_min], 11, pal["text"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		_label(Vector2(center.x, center.y + r + 33.0), "%d м" % dist_m, 11, muted, HORIZONTAL_ALIGNMENT_CENTER)
	if game.active_quest_id != "":
		draw_circle(center + Vector2(-27.0, -27.0), 5.5, Color("#C98A12"))
		draw_circle(center + Vector2(-27.0, -27.0), 2.2, Color("#FFF1B8"))


func _draw_joystick(pal: Dictionary, _interactive: bool) -> void:
	var base: Vector2 = _joy_base()
	var active: bool = joy_pointer != -1
	var card: Color = pal["card"] as Color
	var shadow: Color = pal["shadow"] as Color
	var accent: Color = pal["accent"] as Color
	var base_col: Color = (pal["active"] as Color).lerp(card, 0.35 if active else 0.65)
	draw_circle(base + Vector2(0.0, 4.0), 74.0, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.1))
	draw_circle(base, 74.0, base_col)
	draw_arc(base, 70.0, 0.0, TAU, 48, (pal["wave"] as Color).lerp(card, 0.25), 4.0, true)
	draw_arc(base, 34.0, 0.0, TAU, 32, (pal["wave"] as Color).lerp(card, 0.4), 2.0, true)
	for i in range(4):
		var a: float = TAU * float(i) / 4.0
		draw_line(base + Vector2(cos(a), sin(a)) * 46.0, base + Vector2(cos(a), sin(a)) * 58.0, pal["wave"] as Color, 2.6, true)
	var knob: Vector2 = base + joy_knob
	draw_circle(knob + Vector2(0.0, 3.0), 31.0, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.3))
	draw_circle(knob, 31.0, card)
	draw_arc(knob, 27.0, 0.0, TAU, 36, accent, 4.0, true)
	draw_circle(knob, 8.0, accent)
	if joy_vector.length() > 0.05:
		draw_line(knob, knob + joy_vector * 18.0, accent, 2.5, true)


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
	draw_arc(center, radius - 1.5, 0.0, TAU, 44, ring_col, 4.0, true)
	match kind:
		"attack":
			var blade_a: Vector2 = center + Vector2(-21.0, 21.0)
			var blade_b: Vector2 = center + Vector2(20.0, -20.0)
			draw_line(blade_a, blade_b, fg, 6.0, true)
			draw_line(blade_a, center + Vector2(-28.0, 28.0), fg, 4.0, true)
			draw_line(center + Vector2(-12.0, -4.0), center + Vector2(4.0, 12.0), fg, 4.5, true)
			draw_arc(center, radius - 12.0, -1.25, 0.1, 16, accent if not highlight else fg, 2.6, true)
		"jump":
			draw_line(center + Vector2(0.0, 15.0), center + Vector2(0.0, -17.0), fg, 5.0, true)
			draw_polyline(PackedVector2Array([center + Vector2(-12.0, -5.0), center + Vector2(0.0, -18.0), center + Vector2(12.0, -5.0)]), fg, 5.0, true)
			draw_arc(center + Vector2(0.0, 20.0), 12.0, 0.2 * PI, 0.8 * PI, 10, fg, 3.0, true)
		"dash":
			draw_polyline(PackedVector2Array([center + Vector2(-16.0, -13.0), center + Vector2(-2.0, 0.0), center + Vector2(-16.0, 13.0)]), fg, 5.0, true)
			draw_polyline(PackedVector2Array([center + Vector2(2.0, -13.0), center + Vector2(16.0, 0.0), center + Vector2(2.0, 13.0)]), fg, 5.0, true)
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
	var ps: float = _press_scale(id)
	_begin_scale(center, ps)
	var shadow: Color = pal["shadow"] as Color
	var card: Color = pal["card"] as Color
	var active: Color = pal["active"] as Color
	var muted: Color = pal["muted"] as Color
	draw_circle(center + Vector2(0.0, 4.0), radius, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.1))
	var bg: Color = card
	var border: Color = active
	var fg: Color = muted
	var skill_name: String = ""
	var locked: bool = true
	var cd: float = 0.0
	var cd_max: float = 1.0
	var p: Player = game.player
	if p != null and p.has_fruit():
		var fid: String = p.current_fruit
		var fd: Dictionary = FruitData.fruit(fid)
		var skills: Array = fd.get("skills", []) as Array
		if slot < skills.size():
			var sk: Dictionary = skills[slot] as Dictionary
			skill_name = String(sk.get("name", "Навык"))
			border = fd.get("color", active) as Color
			fg = pal["text"] as Color
			var mastery: float = p.get_fruit_mastery(fid)
			locked = mastery < FruitData.mastery_threshold(slot)
			cd = p.get_skill_cooldown(slot)
			if slot < p.skill_max_cd.size():
				cd_max = maxf(0.01, float(p.skill_max_cd[slot]))
	draw_circle(center, radius, bg)
	draw_arc(center, radius - 1.5, 0.0, TAU, 36, border, 4.0, true)
	if locked:
		# замок
		var lc: Color = muted
		draw_arc(center + Vector2(0.0, -3.0), 6.5, PI, TAU, 12, lc, 2.6, true)
		_card(Rect2(center.x - 9.0, center.y - 3.0, 18.0, 14.0), lc, 8)
		draw_circle(center + Vector2(0.0, 4.0), 2.2, bg)
	else:
		var lines: Array[String] = _split_two_lines(skill_name, 11, radius * 1.62)
		if lines.size() == 1:
			_label(Vector2(center.x, center.y + 4.0), _fit_text(lines[0], 11, radius * 1.62), 11, fg, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_label(Vector2(center.x, center.y - 2.0), _fit_text(lines[0], 11, radius * 1.62), 11, fg, HORIZONTAL_ALIGNMENT_CENTER)
			_label(Vector2(center.x, center.y + 11.0), _fit_text(lines[1], 11, radius * 1.62), 11, fg, HORIZONTAL_ALIGNMENT_CENTER)
		if cd > 0.0:
			var ratio: float = clampf(cd / cd_max, 0.0, 1.0)
			var pts: PackedVector2Array = PackedVector2Array([center])
			var steps: int = 24
			var start_a: float = -PI * 0.5
			for i in range(steps + 1):
				var a: float = start_a + TAU * ratio * float(i) / float(steps)
				pts.append(center + Vector2(cos(a), sin(a)) * (radius - 3.0))
			draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.48))
			_label(Vector2(center.x, center.y + 5.0), "%.1f" % cd, 13, Color(1.0, 1.0, 1.0, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	# Бейдж клавиши
	var badge: Vector2 = center + Vector2(-radius * 0.72, -radius * 0.72)
	draw_circle(badge, 11.5, active)
	draw_arc(badge, 11.5, 0.0, TAU, 20, border, 1.6, true)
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
		"faction":
			want_w = 980.0
			want_h = 620.0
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
		"quest":
			want_w = 860.0
			want_h = 640.0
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
	draw_style_box(_sb_flat(pal["card"] as Color, 22, Color(0.0, 0.0, 0.0, 0.0), 0, Color(shadow.r, shadow.g, shadow.b, sh_a), 18, Vector2(0.0, 8.0)), panel)
	match modal_kind:
		"faction":
			_modal_faction(panel, pal)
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
		draw_line(c + Vector2(-8.0, -8.0), c + Vector2(8.0, 8.0), fg, 3.0, true)
		draw_line(c + Vector2(8.0, -8.0), c + Vector2(-8.0, 8.0), fg, 3.0, true)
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
			bg = Color("#FBE0E0")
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
		draw_arc(ic, 16.0, 0.0, TAU, 26, col, 3.0, true)
		draw_arc(ic, 9.0, 0.0, TAU, 20, col, 2.4, true)
		draw_circle(ic, 3.5, col)
		for i in range(4):
			var a: float = TAU * float(i) / 4.0 + 0.4
			draw_line(ic + Vector2(cos(a), sin(a)) * 19.0, ic + Vector2(cos(a), sin(a)) * 24.0, col, 2.4, true)
	elif key == "instinct":
		_ellipse(ic, 17.0, 10.0, col, 20)
		draw_circle(ic, 6.0, Color(0.0, 0.0, 0.0, 0.4))
		draw_circle(ic, 2.6, col)
	else:
		draw_polyline(PackedVector2Array([ic + Vector2(-10.0, 2.0), ic + Vector2(0.0, -9.0), ic + Vector2(10.0, 2.0)]), col, 3.4, true)
		draw_polyline(PackedVector2Array([ic + Vector2(-10.0, 12.0), ic + Vector2(0.0, 1.0), ic + Vector2(10.0, 12.0)]), col, 3.4, true)


func _draw_boat_emblem(center: Vector2, tid: String, col: Color, sc: float) -> void:
	var white: Color = Color(1.0, 1.0, 1.0, 0.95)
	draw_arc(center + Vector2(0.0, 22.0) * sc, 34.0 * sc, 0.15 * PI, 0.85 * PI, 16, Color(col.r, col.g, col.b, 0.55), 3.0 * sc, true)
	var hull: PackedVector2Array = PackedVector2Array([
		center + Vector2(-36.0, 4.0) * sc, center + Vector2(36.0, 4.0) * sc,
		center + Vector2(24.0, 22.0) * sc, center + Vector2(-26.0, 22.0) * sc
	])
	draw_colored_polygon(hull, col)
	draw_polyline(PackedVector2Array([hull[0], hull[3], hull[2], hull[1], hull[0]]), col.lightened(0.3), 2.5 * sc, true)
	if tid == "speed":
		draw_rect(Rect2(center + Vector2(-13.0, -9.0) * sc, Vector2(27.0, 13.0) * sc), white)
		draw_rect(Rect2(center + Vector2(19.0, -3.0) * sc, Vector2(9.0, 7.0) * sc), col.darkened(0.3))
		draw_arc(center + Vector2(-38.0, 14.0) * sc, 10.0 * sc, 0.55 * PI, 1.45 * PI, 8, Color(col.r, col.g, col.b, 0.7), 3.0 * sc, true)
	else:
		draw_line(center + Vector2(0.0, 4.0) * sc, center + Vector2(0.0, -40.0) * sc, white, 3.0 * sc, true)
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
# Стартовый экран: выбор героини и её комнаты + логотип
# ---------------------------------------------------------------------------

func _draw_logo(center: Vector2, s: float) -> void:
	if not _logo_checked:
		_logo_checked = true
		if ResourceLoader.exists("res://assets/logo.png"):
			_logo_tex = load("res://assets/logo.png") as Texture2D
	if _logo_tex != null:
		draw_texture_rect(_logo_tex, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false)
		return
	# Процедурная эмблема Tyan Fruits: squircle, волны и плод с листиком.
	var rect: Rect2 = Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s))
	_card(rect, Color("#0B67A3"), 22, Color(0.0, 0.0, 0.0, 0.0), 0, Color(0.06, 0.18, 0.29, 0.22), 6, Vector2(0.0, 3.0))
	draw_circle(center + Vector2(0.0, 2.0), s * 0.27, Color("#FFB347"))
	draw_circle(center + Vector2(-s * 0.09, -s * 0.06), s * 0.09, Color("#FFE0A8"))
	draw_line(center + Vector2(s * 0.03, -s * 0.20), center + Vector2(s * 0.15, -s * 0.31), Color("#4A7C3A"), s * 0.055, true)
	_ellipse(center + Vector2(s * 0.20, -s * 0.30), s * 0.11, s * 0.05, Color("#5DB96F"), 12)
	draw_arc(center + Vector2(0.0, s * 0.12), s * 0.34, 0.30, PI - 0.30, 14, Color("#8FD8FF"), s * 0.055, true)
	draw_arc(center + Vector2(0.0, s * 0.20), s * 0.38, 0.42, PI - 0.42, 14, Color("#EBF8FF"), s * 0.038, true)


func _modal_faction(panel: Rect2, pal: Dictionary) -> void:
	var text: Color = pal["text"] as Color
	var muted: Color = pal["muted"] as Color
	var accent: Color = pal["accent"] as Color
	var cx: float = panel.get_center().x
	# Шапка: логотип и название.
	_draw_logo(Vector2(panel.position.x + 70.0, panel.position.y + 58.0), 76.0)
	_label(Vector2(panel.position.x + 122.0, panel.position.y + 56.0), "Tyan Fruits", 32, accent)
	_label(Vector2(panel.position.x + 122.0, panel.position.y + 82.0), "Выберите героиню и её комнату", 15, text)
	_label(Vector2(panel.end.x - 32.0, panel.position.y + 52.0), "Героиню можно сменить", 12, muted, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(Vector2(panel.end.x - 32.0, panel.position.y + 70.0), "в меню «Персонаж»", 12, muted, HORIZONTAL_ALIGNMENT_RIGHT)

	var gap: float = 20.0
	var cw: float = (panel.size.x - 56.0 - gap) * 0.5
	var top: float = panel.position.y + 112.0
	var ch: float = panel.end.y - 50.0 - top
	var ids: Array[String] = ["hero_izumi", "hero_akari"]
	var hero_ids: Array[String] = ["izumi", "akari"]
	var titles: Array[String] = ["Идзуми · Пират", "Акари · Дозорный"]
	var rooms: Array[String] = ["Небесно-лазурная комната", "Персиково-коралловая комната"]
	var descs: Array[String] = [
		"Тёмно-синие волосы с небесными прядями, светлая накидка с голубым акцентом. В комнате — окно, стол с картой архипелага, полка и ковёр.",
		"Каштаново-коралловые волосы, светлая туника с коралловым акцентом. В комнате — бумажный фонарик, катана на подставке, подушки и окно с облаками."
	]
	var btn_labels: Array[String] = ["Выбрать Идзуми", "Выбрать Акари"]
	var now: float = _now_t()
	for i in range(2):
		var cr: Rect2 = Rect2(panel.position.x + 28.0 + float(i) * (cw + gap), top, cw, ch)
		var id: String = ids[i]
		var ps: float = _press_scale(id)
		_begin_scale(cr.get_center(), ps)
		_card(cr, pal["active"] as Color, 22, Color(0.0, 0.0, 0.0, 0.0), 0, pal["shadow"] as Color, 5, Vector2(0.0, 3.0))
		var room_rect: Rect2 = Rect2(cr.position.x + 16.0, cr.position.y + 16.0, cr.size.x - 32.0, 224.0)
		_draw_heroine_room(room_rect, hero_ids[i], now)
		_label(Vector2(cr.get_center().x, cr.position.y + 268.0), titles[i], 22, text, HORIZONTAL_ALIGNMENT_CENTER)
		_label(Vector2(cr.get_center().x, cr.position.y + 290.0), rooms[i], 13, accent, HORIZONTAL_ALIGNMENT_CENTER)
		_wrap(Rect2(cr.position.x + 22.0, cr.position.y + 302.0, cr.size.x - 44.0, 52.0), descs[i], 12, muted, 3, HORIZONTAL_ALIGNMENT_CENTER)
		var btn_rect: Rect2 = Rect2(cr.position.x + 18.0, cr.end.y - 60.0, cr.size.x - 36.0, 46.0)
		_btn(btn_rect, id, btn_labels[i], "primary" if i == 0 else "secondary", pal, {}, 16, false)
		_end_scale()
		_push_region(id, btn_rect)
	_label(Vector2(cx, panel.end.y - 22.0), "Выбор сохраняется автоматически · уровень и плоды остаются при смене героини", 12, muted, HORIZONTAL_ALIGNMENT_CENTER)


## Процедурная комната выбранной героини.
func _draw_heroine_room(area: Rect2, hero_id: String, t: float) -> void:
	if hero_id == "akari":
		_draw_room_akari(area, t)
	else:
		_draw_room_izumi(area, t)


func _draw_room_izumi(area: Rect2, t: float) -> void:
	var wall: Color = Color("#CDEBFF")
	var floor_col: Color = Color("#BFE3FF")
	var accent: Color = Color("#3FB4F0")
	var deep: Color = Color("#2B5FA8")
	var wood: Color = Color("#C79A6B")
	var white: Color = Color("#F7FBFF")
	_card(area, wall, 18)
	var floor_rect: Rect2 = Rect2(area.position.x + 4.0, area.position.y + area.size.y * 0.68, area.size.x - 8.0, area.size.y * 0.32 - 4.0)
	_card(floor_rect, floor_col, 14)
	# Окно слева: рама, небо, облака и солнце.
	var wx: float = area.position.x + 26.0
	var wy: float = area.position.y + 24.0
	var ww: float = 118.0
	var wh: float = 88.0
	_card(Rect2(wx, wy, ww, wh), white, 8)
	_card(Rect2(wx + 7.0, wy + 7.0, ww - 14.0, wh - 14.0), Color("#8FD8FF"), 8)
	draw_circle(Vector2(wx + ww - 28.0, wy + 28.0), 10.0, Color("#FFE680"))
	draw_circle(Vector2(wx + 34.0 + sin(t * 0.5) * 4.0, wy + 40.0), 10.0, Color(1.0, 1.0, 1.0, 0.9))
	draw_circle(Vector2(wx + 48.0 + sin(t * 0.5) * 4.0, wy + 44.0), 8.0, Color(1.0, 1.0, 1.0, 0.9))
	draw_line(Vector2(wx + ww * 0.5, wy + 7.0), Vector2(wx + ww * 0.5, wy + wh - 7.0), white, 5.0, true)
	draw_line(Vector2(wx + 7.0, wy + wh * 0.5), Vector2(wx + ww - 7.0, wy + wh * 0.5), white, 5.0, true)
	# Полка справа с книгами.
	var sx: float = area.end.x - 96.0
	var sy: float = area.position.y + 26.0
	_card(Rect2(sx, sy, 70.0, 104.0), Color("#EAF6FF"), 8)
	_card(Rect2(sx + 5.0, sy + 44.0, 60.0, 5.0), wood, 2)
	_card(Rect2(sx + 5.0, sy + 82.0, 60.0, 5.0), wood, 2)
	var books: Array[Color] = [deep, accent, Color("#F7FBFF"), Color("#FF9A86"), accent, white]
	for i in range(6):
		var bx: float = sx + 9.0 + float(i) * 8.4
		var bh: float = 24.0 + float((i * 5) % 11)
		var by: float = (sy + 44.0 if i < 3 else sy + 82.0) - bh
		_card(Rect2(bx, by, 6.5, bh), books[i], 2)
	# Стол с картой архипелага.
	var tx: float = area.position.x + area.size.x * 0.34
	var ty: float = area.position.y + 122.0
	_card(Rect2(tx + 10.0, ty + 46.0, 8.0, 34.0), wood.darkened(0.18), 3)
	_card(Rect2(tx + 124.0, ty + 46.0, 8.0, 34.0), wood.darkened(0.18), 3)
	_card(Rect2(tx, ty, 142.0, 52.0), wood, 8)
	_card(Rect2(tx + 8.0, ty + 6.0, 126.0, 40.0), Color("#F7FBFF"), 6)
	# Острова и маршрут на карте.
	var isl_pts: Array[Vector2] = [Vector2(tx + 28.0, ty + 30.0), Vector2(tx + 64.0, ty + 20.0), Vector2(tx + 96.0, ty + 34.0)]
	for ip in isl_pts:
		_ellipse(ip, 9.0, 5.0, Color("#79C97D"), 12)
		_ellipse(ip + Vector2(1.0, -1.0), 4.0, 2.0, Color("#9AD99A"), 10)
	draw_arc(Vector2(tx + 70.0, ty + 26.0), 44.0, -1.15, 0.95, 16, accent, 1.6, true)
	draw_circle(Vector2(tx + 108.0, ty + 18.0), 2.6, Color("#F2A93B"))
	# Ковёр на полу.
	_ellipse(Vector2(area.get_center().x, area.position.y + area.size.y * 0.83), 128.0, 26.0, Color("#7FC8F0"), 22)
	_ellipse(Vector2(area.get_center().x, area.position.y + area.size.y * 0.83), 100.0, 18.0, Color("#CDEBFF"), 22)
	draw_arc(Vector2(area.get_center().x, area.position.y + area.size.y * 0.83), 112.0, 0.0, TAU, 26, accent, 2.0, true)
	# Фигурка Идзуми в комнате.
	var hc: Vector2 = Vector2(area.position.x + area.size.x * 0.20, area.position.y + area.size.y * 0.80)
	var bob: float = sin(t * 1.8) * 2.0
	_ellipse(hc + Vector2(-13.0, -34.0 + bob), 5.5, 15.0, deep, 12)
	_ellipse(hc + Vector2(13.0, -34.0 + bob), 5.5, 15.0, deep, 12)
	_ellipse(hc + Vector2(-13.0, -27.0 + bob), 3.0, 9.0, Color("#6FC4F2"), 10)
	_ellipse(hc + Vector2(13.0, -27.0 + bob), 3.0, 9.0, Color("#6FC4F2"), 10)
	_ellipse(hc + Vector2(0.0, -8.0 + bob), 19.0, 24.0, Color("#EAF6FF"), 16)
	_ellipse(hc + Vector2(0.0, -4.0 + bob), 19.0, 22.0, Color("#FFFFFF"), 16)
	draw_arc(hc + Vector2(0.0, -12.0 + bob), 14.0, 0.35, PI - 0.35, 12, accent, 3.0, true)
	draw_circle(hc + Vector2(0.0, -44.0 + bob), 11.5, Color("#F2C9A0"))
	draw_circle(hc + Vector2(0.0, -47.0 + bob), 12.0, deep)
	draw_arc(hc + Vector2(0.0, -47.0 + bob), 11.0, PI * 1.04, TAU * 0.96, 12, Color("#6FC4F2"), 3.0, true)
	draw_circle(hc + Vector2(10.0, -54.0 + bob), 3.2, accent)
	draw_circle(hc + Vector2(-4.0, -43.0 + bob), 1.6, Color("#17232E"))
	draw_circle(hc + Vector2(4.0, -43.0 + bob), 1.6, Color("#17232E"))
	# Голубой акцент — подвесной фонарик у окна.
	draw_line(Vector2(area.position.x + 168.0, area.position.y), Vector2(area.position.x + 168.0, area.position.y + 26.0), deep, 2.0, true)
	draw_circle(Vector2(area.position.x + 168.0, area.position.y + 34.0), 9.0, accent)
	draw_circle(Vector2(area.position.x + 166.0, area.position.y + 31.0), 3.0, Color("#EBF8FF"))


func _draw_room_akari(area: Rect2, t: float) -> void:
	var wall: Color = Color("#FFE4D6")
	var floor_col: Color = Color("#FFD0BE")
	var accent: Color = Color("#FF7B6B")
	var hair: Color = Color("#B65A3C")
	var hair_l: Color = Color("#F08D70")
	var white: Color = Color("#FFF7EF")
	_card(area, wall, 18)
	var floor_rect: Rect2 = Rect2(area.position.x + 4.0, area.position.y + area.size.y * 0.68, area.size.x - 8.0, area.size.y * 0.32 - 4.0)
	_card(floor_rect, floor_col, 14)
	# Окно с облаками справа.
	var wx: float = area.end.x - 128.0
	var wy: float = area.position.y + 24.0
	var ww: float = 104.0
	var wh: float = 86.0
	_card(Rect2(wx, wy, ww, wh), white, 8)
	_card(Rect2(wx + 7.0, wy + 7.0, ww - 14.0, wh - 14.0), Color("#FFC9A8"), 8)
	draw_circle(Vector2(wx + 30.0, wy + 28.0), 9.0, Color("#FFE6A8"))
	var drift: float = sin(t * 0.45) * 5.0
	draw_circle(Vector2(wx + 56.0 + drift, wy + 46.0), 11.0, Color(1.0, 1.0, 1.0, 0.92))
	draw_circle(Vector2(wx + 72.0 + drift, wy + 50.0), 9.0, Color(1.0, 1.0, 1.0, 0.92))
	draw_circle(Vector2(wx + 42.0 + drift, wy + 51.0), 7.5, Color(1.0, 1.0, 1.0, 0.92))
	draw_line(Vector2(wx + ww * 0.5, wy + 7.0), Vector2(wx + ww * 0.5, wy + wh - 7.0), white, 5.0, true)
	draw_line(Vector2(wx + 7.0, wy + wh * 0.5), Vector2(wx + ww - 7.0, wy + wh * 0.5), white, 5.0, true)
	# Бумажный фонарик под потолком.
	var lc: Vector2 = Vector2(area.position.x + 148.0, area.position.y + 46.0)
	var sway: float = sin(t * 1.3) * 0.06
	lc += Vector2(sin(sway) * 14.0, 0.0)
	draw_line(Vector2(area.position.x + 148.0, area.position.y), lc + Vector2(0.0, -22.0), hair, 2.4, true)
	draw_circle(lc, 30.0, Color(1.0, 0.88, 0.70, 0.28))
	_ellipse(lc, 16.0, 21.0, Color("#FFF6E0"), 18)
	draw_arc(lc, 11.0, 0.0, TAU, 16, Color("#E8B98F"), 1.4, true)
	draw_line(lc + Vector2(-13.0, -8.0), lc + Vector2(13.0, -8.0), Color("#E8B98F"), 1.4, true)
	draw_line(lc + Vector2(-15.0, 2.0), lc + Vector2(15.0, 2.0), Color("#E8B98F"), 1.4, true)
	draw_line(lc + Vector2(-11.0, 11.0), lc + Vector2(11.0, 11.0), Color("#E8B98F"), 1.4, true)
	_card(Rect2(lc.x - 8.0, lc.y - 24.0, 16.0, 5.0), hair, 2)
	_card(Rect2(lc.x - 8.0, lc.y + 19.0, 16.0, 5.0), hair, 2)
	# Катана на подставке слева.
	var kx: float = area.position.x + 34.0
	var ky: float = area.position.y + 118.0
	_card(Rect2(kx, ky + 36.0, 96.0, 7.0), Color("#8A5A3C"), 3)
	_card(Rect2(kx + 14.0, ky + 10.0, 7.0, 34.0), Color("#8A5A3C"), 3)
	_card(Rect2(kx + 72.0, ky + 10.0, 7.0, 34.0), Color("#8A5A3C"), 3)
	# Клинок и рукоять на подставке.
	draw_line(Vector2(kx + 22.0, ky + 16.0), Vector2(kx + 78.0, ky - 2.0), Color("#EAF1F7"), 5.0, true)
	draw_line(Vector2(kx + 24.0, ky + 15.4), Vector2(kx + 76.0, ky - 1.6), Color("#FFFFFF"), 1.8, true)
	draw_line(Vector2(kx + 10.0, ky + 20.0), Vector2(kx + 24.0, ky + 15.6), Color("#3E3A4E"), 6.0, true)
	draw_line(Vector2(kx + 12.0, ky + 19.4), Vector2(kx + 21.0, ky + 16.5), accent, 2.0, true)
	draw_line(Vector2(kx + 22.0, ky + 9.0), Vector2(kx + 26.0, ky + 23.0), Color("#F2A93B"), 3.0, true)
	# Подушки на полу.
	var floor_y: float = area.position.y + area.size.y * 0.82
	var pcx: float = area.get_center().x + 36.0
	_card(Rect2(pcx - 66.0, floor_y - 20.0, 64.0, 40.0), Color("#FF9A86"), 16)
	_card(Rect2(pcx + 6.0, floor_y - 26.0, 70.0, 42.0), Color("#FFC2A8"), 16)
	_card(Rect2(pcx - 34.0, floor_y - 8.0, 48.0, 34.0), Color("#FFF3E6"), 14)
	draw_circle(Vector2(pcx - 32.0, floor_y), 3.0, accent)
	draw_circle(Vector2(pcx + 41.0, floor_y - 5.0), 3.0, hair)
	draw_circle(Vector2(pcx - 10.0, floor_y + 9.0), 2.6, Color("#F2A93B"))
	# Фигурка Акари в комнате.
	var hc: Vector2 = Vector2(area.position.x + area.size.x * 0.28, area.position.y + area.size.y * 0.78)
	var bob: float = sin(t * 1.8 + 1.0) * 2.0
	_ellipse(hc + Vector2(0.0, -36.0 + bob), 14.0, 14.0, hair, 16)
	_ellipse(hc + Vector2(0.0, -8.0 + bob), 20.0, 24.0, white, 16)
	_ellipse(hc + Vector2(0.0, -4.0 + bob), 14.0, 19.0, Color("#FFE9D8"), 14)
	draw_line(hc + Vector2(-15.0, -8.0 + bob), hc + Vector2(15.0, -6.0 + bob), accent, 4.0, true)
	draw_line(hc + Vector2(-9.0, -16.0 + bob), hc + Vector2(-2.0, -23.0 + bob), accent, 2.5, true)
	draw_circle(hc + Vector2(0.0, -44.0 + bob), 11.5, Color("#F2C9A0"))
	draw_circle(hc + Vector2(0.0, -47.0 + bob), 12.0, hair)
	draw_arc(hc + Vector2(0.0, -47.0 + bob), 11.0, PI * 1.04, TAU * 0.96, 12, hair_l, 3.2, true)
	draw_circle(hc + Vector2(9.5, -55.0 + bob), 3.6, accent)
	draw_circle(hc + Vector2(-4.0, -43.0 + bob), 1.6, Color("#17232E"))
	draw_circle(hc + Vector2(4.0, -43.0 + bob), 1.6, Color("#17232E"))


# ---------------------------------------------------------------------------
# Модалка: персонаж
# ---------------------------------------------------------------------------

func _modal_character(panel: Rect2, pal: Dictionary) -> void:
	var p: Player = game.player
	if p == null:
		return
	var hero_title: String = Player.hero_display_name(p.selected_hero)
	var fac_show: String = p.faction if p.faction != "" else "героиня не выбрана"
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
	# Смена героини без потери уровня и плодов.
	_label(Vector2(rx, right.position.y + 32.0), "Героиня: %s" % hero_title, 16, pal["text"] as Color)
	var hgap: float = 8.0
	var hbw: float = (right.size.x - 30.0 - hgap) * 0.5
	var hby: float = right.position.y + 42.0
	_btn(Rect2(rx - 4.0, hby, hbw, 34.0), "hero_izumi", "Идзуми", "primary" if p.selected_hero != "akari" else "secondary", pal, {}, 13)
	_btn(Rect2(rx - 4.0 + hbw + hgap, hby, hbw, 34.0), "hero_akari", "Акари", "primary" if p.selected_hero == "akari" else "secondary", pal, {}, 13)
	_label(Vector2(rx, right.position.y + 96.0), "Смена героини сохраняет уровень, плоды и техники", 11, pal["muted"] as Color)
	var ty: float = right.position.y + 108.0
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
	var fruit_txt: String = FruitData.fruit_name(p.current_fruit) if p.has_fruit() else "нет"
	var info_lines: Array[String] = [
		"Меч: +%d" % p.weapon_level,
		"Лодка: %s" % boat_name,
		"Плод: %s" % fruit_txt,
		"Плоды в сундуке: %d" % p.fruit_inventory.size(),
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
		var col: Color = info.get("color", Color("#0B67A3")) as Color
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
	draw_line(c1 + Vector2(-24.0, 24.0), c1 + Vector2(24.0, -24.0), Color("#E8F1FA"), 6.0, true)
	draw_line(c1 + Vector2(-13.0, -5.0), c1 + Vector2(5.0, 13.0), Color("#F2C14E"), 5.0, true)
	draw_line(c1 + Vector2(-24.0, 24.0), c1 + Vector2(-33.0, 33.0), Color("#8B6B45"), 5.0, true)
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
	draw_line(c2 + Vector2(0.0, -16.0), c2 + Vector2(0.0, 16.0), Color(1.0, 1.0, 1.0, 1.0), 7.0, true)
	draw_line(c2 + Vector2(-16.0, 0.0), c2 + Vector2(16.0, 0.0), Color(1.0, 1.0, 1.0, 1.0), 7.0, true)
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
		_wrap(Rect2(panel.position.x + 28.0, panel.position.y + 96.0, panel.size.x - 56.0, 70.0), "На этом острове пока нет доступных заданий для вашей героини. Загляните к другим квестодателям или смените героиню в меню «Персонаж».", 15, pal["muted"] as Color, 3)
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
	var cur_name: String = FruitData.fruit_name(p.current_fruit) if p.has_fruit() else "нет"
	var sub: String = "Текущий плод: %s · Сундук: %d" % [cur_name, p.fruit_inventory.size()]
	_modal_header(panel, "Плоды", sub, pal, true)
	var top: float = panel.position.y + 84.0
	var col_h: float = panel.end.y - 22.0 - top
	var left_w: float = 276.0
	var left: Rect2 = Rect2(panel.position.x + 28.0, top, left_w, col_h)
	_card(left, pal["active"] as Color, 22)
	var lx: float = left.position.x + 18.0
	_label(Vector2(lx, left.position.y + 32.0), "Текущий плод", 15, pal["text"] as Color)
	if p.has_fruit():
		var fd: Dictionary = FruitData.fruit(p.current_fruit)
		var col: Color = fd.get("color", Color("#8CCBFF")) as Color
		var rarity: String = String(fd.get("rarity", "common"))
		var fc: Vector2 = Vector2(lx + 22.0, left.position.y + 62.0)
		FruitVisuals.draw_fruit_icon(self, p.current_fruit, fc, 42.0, _now_t())
		_label(Vector2(lx + 50.0, left.position.y + 62.0), _fit_text(String(fd.get("name", "Плод")), 19, left.size.x - 86.0), 19, pal["text"] as Color)
		var rc: Color = FruitData.rarity_color(rarity).darkened(0.28)
		_label(Vector2(lx + 50.0, left.position.y + 80.0), FruitData.rarity_name(rarity), 12, rc)
		_wrap(Rect2(lx, left.position.y + 98.0, left.size.x - 36.0, 54.0), String(fd.get("desc", "")), 12, pal["muted"] as Color, 3)
		var mastery: float = p.get_fruit_mastery(p.current_fruit)
		var my: float = left.position.y + 168.0
		_label(Vector2(lx, my), "Мастерство: %.0f" % mastery, 13, pal["text"] as Color)
		var mbar: Rect2 = Rect2(lx, my + 10.0, left.size.x - 36.0, 10.0)
		_card(mbar, pal["card"] as Color, 8)
		var mr: float = clampf(mastery / 70.0, 0.0, 1.0)
		if mr > 0.0:
			_card(Rect2(mbar.position.x, mbar.position.y, maxf(10.0, mbar.size.x * mr), mbar.size.y), col, 8)
		var skills: Array = fd.get("skills", []) as Array
		var sy: float = my + 44.0
		var keys_l: Array[String] = ["Z", "X", "C"]
		for s in range(skills.size()):
			var sk: Dictionary = skills[s] as Dictionary
			var th: float = FruitData.mastery_threshold(s)
			var open_s: bool = mastery >= th
			var sk_col: Color = pal["text"] as Color if open_s else pal["muted"] as Color
			_label(Vector2(lx, sy), _fit_text("%s · %s" % [keys_l[s % 3], String(sk.get("name", "Навык"))], 13, left.size.x - 98.0), 13, sk_col)
			var th_txt: String = "открыт" if open_s else "маст. %.0f" % th
			_label(Vector2(left.end.x - 18.0, sy), th_txt, 11, pal["accent"] as Color if open_s else pal["muted"] as Color, HORIZONTAL_ALIGNMENT_RIGHT)
			sy += 24.0
		var hint_y: float = maxf(sy + 2.0, left.end.y - 42.0)
		_wrap(Rect2(lx, hint_y, left.size.x - 36.0, 42.0), "Съешьте другой плод из сундука, чтобы заменить текущий.", 11, pal["muted"] as Color, 3)
	else:
		_wrap(Rect2(lx, left.position.y + 48.0, left.size.x - 36.0, 96.0), "Герой пока не съел ни одного плода. Купите плод у торговца или покрутите барабан у Крутильщика.", 13, pal["muted"] as Color, 5)

	var right: Rect2 = Rect2(left.end.x + 16.0, top, panel.end.x - 28.0 - (left.end.x + 16.0), col_h)
	_card(right, pal["active"] as Color, 22)
	var rx: float = right.position.x + 16.0
	_label(Vector2(rx, right.position.y + 30.0), "Сундук плодов", 15, pal["text"] as Color)
	var pages: int = _fruit_pages()
	_label(Vector2(right.end.x - 16.0, right.position.y + 30.0), "Стр. %d / %d" % [fruit_page + 1, pages], 12, pal["muted"] as Color, HORIZONTAL_ALIGNMENT_RIGHT)
	var inv: Array[String] = p.fruit_inventory
	if inv.is_empty():
		_wrap(Rect2(rx, right.position.y + 50.0, right.size.x - 32.0, 96.0), "Сундук пуст. Все новые плоды сначала попадают сюда — их можно съесть, хранить или выбросить.", 13, pal["muted"] as Color, 4)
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
		_label(Vector2(rdx + 52.0, res_rect.position.y + 58.0), "%s · добавлен в сундук" % FruitData.rarity_name(rrar), 13, rrcol)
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




