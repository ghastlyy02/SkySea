class_name HudOverlay
extends Control

## Лёгкий слой поверх HUD: компас, джойстик, индикатор прицела навыка и подпись FPS.
## Основной HUD перерисовывается только при смене состояния, поэтому перетаскивание
## джойстика (события каждый кадр) больше не вызывает тяжёлый _draw() всего HUD.

var hud = null
var _sb_card: StyleBoxFlat = null
var _tick: float = 0.0
var _fps_seen: String = "~"
var _q_dx: int = 99999
var _q_dy: int = 99999
var _q_dist: int = -1
var _q_isl: String = "~"
var _q_quest: bool = false
var _was_visible: bool = false
var _flash_t: float = 0.0
var _flash_dur: float = 0.0
var _flash_col: Color = Color(1.0, 1.0, 1.0, 0.0)


## Экранная вспышка (фиолетовый финал C East): плавно гаснет за duration секунд.
func start_flash(color: Color, duration: float) -> void:
	_flash_col = color
	_flash_dur = maxf(0.05, duration)
	_flash_t = _flash_dur
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)


func _ensure_style() -> void:
	if _sb_card != null:
		return
	var pal: Dictionary = WorldData.palette()
	_sb_card = StyleBoxFlat.new()
	_sb_card.bg_color = pal["card"] as Color
	_sb_card.set_corner_radius_all(22)
	_sb_card.set_border_width_all(0)
	_sb_card.shadow_color = pal["shadow"] as Color
	_sb_card.shadow_size = 6
	_sb_card.shadow_offset = Vector2(0.0, 3.0)


func _process(delta: float) -> void:
	if hud == null:
		return
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		queue_redraw()
	var g: SkySeaMain = hud.game
	var vis: bool = g != null and g.game_started and hud.modal_kind == ""
	if visible != vis:
		visible = vis
		if vis:
			queue_redraw()
	if not vis:
		_was_visible = false
		return
	# Подпись FPS обновляется 2 раза/с; перерисовываем только при смене текста.
	if _fps_seen != hud._fps_text:
		_fps_seen = hud._fps_text
		queue_redraw()
	_tick += delta
	if _tick < 0.1:
		return
	_tick = 0.0
	if g.player == null:
		return
	var ppos: Vector2 = g.player.global_position
	var isl: Dictionary = g.compass_target_info()
	var cisl: String = String(isl.get("id", "")) if not isl.is_empty() else ""
	var dxq: int = 0
	var dyq: int = 0
	var dq: int = -1
	if not isl.is_empty():
		var to_t: Vector2 = (isl.get("pos", Vector2.ZERO) as Vector2) - ppos
		var dl: float = to_t.length()
		dq = int(round(dl / 24.0))
		if dl > 1.0:
			dxq = int(round(to_t.x / dl * 12.0))
			dyq = int(round(to_t.y / dl * 12.0))
	var quest_on: bool = g.active_quest_id != ""
	if dxq != _q_dx or dyq != _q_dy or dq != _q_dist or cisl != _q_isl or quest_on != _q_quest:
		_q_dx = dxq
		_q_dy = dyq
		_q_dist = dq
		_q_isl = cisl
		_q_quest = quest_on
		queue_redraw()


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


func _tw(text: String, fsize: int) -> float:
	return ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x


func _fit_text(text: String, fsize: int, max_w: float) -> String:
	var f: Font = ThemeDB.fallback_font
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return text
	var out: String = text
	while out.length() > 1 and f.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
		out = out.substr(0, out.length() - 1)
	return out + "…"


func _draw() -> void:
	if hud == null:
		return
	var g: SkySeaMain = hud.game
	if g == null or not g.game_started or g.player == null or hud.modal_kind != "":
		return
	var pal: Dictionary = WorldData.palette()
	_ensure_style()
	var muted: Color = pal["muted"] as Color
	if _fps_seen != "":
		_label(Vector2(22.0, 25.0), _fps_seen, 9, muted)
	_draw_compass(pal, g)
	_draw_joystick(pal)
	_draw_aim(g, pal)
	if _flash_t > 0.0:
		var fa: float = clampf(_flash_t / maxf(0.01, _flash_dur), 0.0, 1.0)
		var fc: Color = _flash_col
		fc.a *= fa * fa
		draw_rect(Rect2(Vector2.ZERO, size), fc)


func _draw_compass(pal: Dictionary, g: SkySeaMain) -> void:
	var center: Vector2 = Vector2(46.0, 58.0)
	var r: float = 31.0
	var card: Color = pal["card"] as Color
	var accent: Color = pal["accent"] as Color
	var muted: Color = pal["muted"] as Color
	var shadow: Color = pal["shadow"] as Color
	draw_style_box(_sb_card, Rect2(14.0, 12.0, 176.0, 108.0))
	draw_circle(center + Vector2(0.0, 2.0), r, Color(shadow.r, shadow.g, shadow.b, shadow.a * 0.9))
	draw_circle(center, r, pal["nested"] as Color)
	draw_arc(center, r - 1.0, 0.0, TAU, 16, pal["active"] as Color, 3.4, false)
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		var len_i: float = 6.0 if i % 4 == 0 else 3.0
		draw_line(center + Vector2(cos(a), sin(a)) * (r - 4.0 - len_i), center + Vector2(cos(a), sin(a)) * (r - 4.0), muted, 1.4, false)
	var isl: Dictionary = g.compass_target_info()
	var dir: Vector2 = Vector2.ZERO
	var dist_m: int = 0
	if not isl.is_empty():
		var to_t: Vector2 = (isl.get("pos", Vector2.ZERO) as Vector2) - g.player.global_position
		var dl: float = to_t.length()
		if dl > 1.0:
			dir = to_t / dl
		dist_m = int(round(dl * 0.25))
	var tx: float = 86.0
	if not isl.is_empty() and dir != Vector2.ZERO:
		var tip: Vector2 = center + dir * 19.0
		var tail: Vector2 = center - dir * 13.0
		var side: Vector2 = dir.orthogonal() * 6.5
		draw_line(tip, center + side, accent, 4.2, false)
		draw_line(tip, center - side, accent, 4.2, false)
		draw_line(tail, center + side, muted, 3.2, false)
		draw_line(tail, center - side, muted, 3.2, false)
		draw_circle(center, 4.0, card)
		draw_arc(center, 4.0, 0.0, TAU, 14, accent, 1.8, false)
		var island_name: String = _fit_text(String(isl.get("name", "")), 12, 94.0)
		var lv_min: int = int(isl.get("level_min", 1))
		_label(Vector2(tx, center.y - 14.0), "Компас · Lv.%d+" % lv_min, 10, muted)
		_label(Vector2(tx, center.y + 3.0), island_name, 12, pal["text"] as Color)
		_label(Vector2(tx, center.y + 21.0), "%d м" % dist_m, 11, accent)
	else:
		_label(Vector2(tx, center.y - 8.0), "Компас", 11, muted)
		_label(Vector2(tx, center.y + 12.0), "Первое море", 12, pal["text"] as Color)
	if g.active_quest_id != "":
		draw_circle(center + Vector2(-22.0, -22.0), 5.0, Color("#C98A12"))
		draw_circle(center + Vector2(-22.0, -22.0), 2.0, Color("#FFF1B8"))


func _draw_joystick(pal: Dictionary) -> void:
	var base: Vector2 = hud._joy_base()
	var active: bool = hud.joy_pointer != -1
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
	var knob: Vector2 = base + hud.joy_knob
	draw_circle(knob + Vector2(0.0, 3.0), 31.0, Color(shadow.r, shadow.g, shadow.b, shadow.a * 1.3))
	draw_circle(knob, 31.0, card)
	draw_arc(knob, 27.0, 0.0, TAU, 14, accent, 4.0, false)
	draw_circle(knob, 8.0, accent)
	if hud.joy_vector.length() > 0.05:
		draw_line(knob, knob + hud.joy_vector * 18.0, accent, 2.5, false)


func _draw_aim(g: SkySeaMain, pal: Dictionary) -> void:
	if hud.pointers.is_empty() or g.player == null:
		return
	var keys: Array = hud.pointers.keys()
	for key in keys:
		var pd: Dictionary = hud.pointers[key] as Dictionary
		var sl: int = int(pd.get("skill", -1))
		if sl < 0:
			continue
		var anchor: Vector2 = hud._skill_slot_center(sl)
		var pos: Vector2 = pd.get("pos", anchor) as Vector2
		var info: Dictionary = g.player.get_active_skill_info(sl)
		var col: Color = info.get("color", pal["accent"] as Color) as Color
		var off: Vector2 = pos - anchor
		var dist: float = off.length()
		var canceled: bool = dist > 115.0
		var dirv: Vector2 = off / dist if dist > 0.5 else Vector2.ZERO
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
