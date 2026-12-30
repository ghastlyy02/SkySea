class_name ChubrikVisuals
extends RefCounted

## Спрайты и процедурный фолбэк чубрика Sable Fruits.
## Тело рисуется всегда; руки — только при активном слоте [1] «Борьба».
## Текстуры res://assets/chubrik_body.png / chubrik_hand_l.png / chubrik_hand_r.png
## подключаются, если они уже сгенерированы; иначе используется пухлый
## беззубый чубрик с крупными глазами и бегающими зрачками.

const BODY_PATH := "res://assets/chubrik_body.png"
const HAND_L_PATH := "res://assets/chubrik_hand_l.png"
const HAND_R_PATH := "res://assets/chubrik_hand_r.png"

static var _checked: bool = false
static var _body: Texture2D = null
static var _hand_l: Texture2D = null
static var _hand_r: Texture2D = null
static var _ellipse_pts: PackedVector2Array = PackedVector2Array()


static func ensure_textures() -> void:
	if _checked:
		return
	_checked = true
	if ResourceLoader.exists(BODY_PATH):
		_body = load(BODY_PATH) as Texture2D
	if ResourceLoader.exists(HAND_L_PATH):
		_hand_l = load(HAND_L_PATH) as Texture2D
	if ResourceLoader.exists(HAND_R_PATH):
		_hand_r = load(HAND_R_PATH) as Texture2D


static func has_textures() -> bool:
	ensure_textures()
	return _body != null


static func hero_tint(hero_id: String, hit_flash: float = 0.0) -> Color:
	var c: Color = Color(0.76, 0.88, 1.0, 1.0) if hero_id == "izumi" else Color(1.0, 0.82, 0.74, 1.0)
	if hit_flash > 0.0:
		c = c.lerp(Color(1.0, 0.65, 0.65, 1.0), clampf(hit_flash * 5.0, 0.0, 1.0))
	return c


static func hero_colors(hero_id: String) -> Dictionary:
	if hero_id == "izumi":
		return {
			"body": Color("#384B63"),
			"light": Color("#7CE8FF"),
			"belly": Color("#EAF3FF"),
			"accent": Color("#4FC3F7"),
			"dark": Color("#203044")
		}
	return {
		"body": Color("#FF9A7A"),
		"light": Color("#FFD0B8"),
		"belly": Color("#FFF1E4"),
		"accent": Color("#FF6B5E"),
		"dark": Color("#8C4638")
	}


static func _ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	if _ellipse_pts.size() != 18:
		_ellipse_pts.resize(18)
	for i in range(18):
		var a: float = TAU * float(i) / 18.0
		_ellipse_pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	canvas.draw_colored_polygon(_ellipse_pts, color)


static func _box(canvas: CanvasItem, rect: Rect2, radius: int, color: Color) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	canvas.draw_style_box(sb, rect)


static func _hand_rect(tex: Texture2D, fallback_size: Vector2, center: Vector2) -> Rect2:
	# Строгий aspect ratio 1:1 (centered): размеры по X и Y масштабируются одинаково.
	var sz: Vector2 = fallback_size
	if tex != null:
		var ts: Vector2 = tex.get_size()
		if ts.x > 0.0 and ts.y > 0.0:
			var k: float = minf(fallback_size.x / ts.x, fallback_size.y / ts.y)
			sz = ts * k
	return Rect2(center - sz * 0.5, sz)


## Основной рендер чубрика. base — точка опоры (низ тела), sc — масштаб 1.0 ≈ 76 px.
static func draw_chubrik(canvas: CanvasItem, base: Vector2, sc: float, hero_id: String, facing: Vector2, t: float, active_slot: String, combo_index: int, attack_anim: float, attack_total: float, hit_flash: float = 0.0, show_hands_override: int = -1) -> void:
	ensure_textures()
	var hid: String = "akari" if hero_id == "akari" else "izumi"
	var cols: Dictionary = hero_colors(hid)
	var fdir: Vector2 = facing
	if fdir.length() < 0.1:
		fdir = Vector2.RIGHT
	fdir = fdir.normalized()
	var show_hands: bool = active_slot == "fight"
	if show_hands_override >= 0:
		show_hands = show_hands_override == 1
	var lunge: float = 0.0
	var lunge_left: float = 0.0
	var lunge_right: float = 0.0
	if show_hands and attack_anim > 0.0:
		var total: float = maxf(attack_total, 0.05)
		var prog: float = 1.0 - clampf(attack_anim / total, 0.0, 1.0)
		lunge = sin(prog * PI)
		if combo_index == 1:
			lunge_left = lunge
		elif combo_index == 2:
			lunge_right = lunge
			lunge_left = lunge * 0.45
		else:
			lunge_right = lunge
			lunge_left = lunge * 0.25
	var breathe: float = sin(t * 3.1) * 0.035
	var sy: float = 1.0 + breathe - lunge * 0.05
	var sx: float = 1.0 / maxf(sy, 0.5)
	var body_h: float = 76.0 * sc * sy
	var body_w: float = 64.0 * sc * sx
	if _body != null:
		var ts: Vector2 = _body.get_size()
		if ts.x > 0.0 and ts.y > 0.0:
			body_w = body_h * ts.x / ts.y
			if body_w > 78.0 * sc:
				body_w = 78.0 * sc
				body_h = body_w * ts.y / ts.x
			# Строгий aspect ratio 1:1: одинаковый масштаб по X и Y, без растяжения.
			var body_scale: float = minf(body_w / ts.x, body_h / ts.y)
			body_w = ts.x * body_scale
			body_h = ts.y * body_scale
	var top_y: float = base.y - body_h
	var body_rect: Rect2 = Rect2(base.x - body_w * 0.5, top_y, body_w, body_h)
	var tint: Color = hero_tint(hid, hit_flash)
	var hand_size: Vector2 = Vector2(24.0 * sc, 22.0 * sc)
	var l_center: Vector2 = Vector2(base.x - body_w * 0.52 - 4.0 * sc, base.y - body_h * 0.46)
	var r_center: Vector2 = Vector2(base.x + body_w * 0.52 + 4.0 * sc, base.y - body_h * 0.46)
	if show_hands:
		l_center += fdir * (20.0 * sc * lunge_left) + Vector2(-fdir.y, fdir.x) * (6.0 * sc * lunge_left)
		r_center += fdir * (24.0 * sc * lunge_right) - Vector2(-fdir.y, fdir.x) * (6.0 * sc * lunge_right)
		var l_col: Color = (cols["accent"] as Color).lightened(0.05)
		var r_col: Color = cols["accent"] as Color
		if _hand_l != null:
			canvas.draw_texture_rect(_hand_l, _hand_rect(_hand_l, hand_size, l_center), false, tint)
		else:
			_ellipse(canvas, l_center, hand_size.x * 0.52, hand_size.y * 0.52, l_col)
			canvas.draw_arc(l_center, hand_size.x * 0.42, 0.0, TAU, 12, (cols["dark"] as Color), 2.0 * sc, true)
		if _hand_r != null:
			canvas.draw_texture_rect(_hand_r, _hand_rect(_hand_r, hand_size, r_center), false, tint)
		else:
			_ellipse(canvas, r_center, hand_size.x * 0.52, hand_size.y * 0.52, r_col)
			canvas.draw_arc(r_center, hand_size.x * 0.42, 0.0, TAU, 12, (cols["dark"] as Color), 2.0 * sc, true)
	if _body != null:
		canvas.draw_texture_rect(_body, body_rect, false, tint)
	else:
		# Процедурный пухлый беззубый чубрик.
		var body_col: Color = cols["body"] as Color
		var light_col: Color = cols["light"] as Color
		var dark_col: Color = cols["dark"] as Color
		if hit_flash > 0.0:
			body_col = body_col.lerp(Color("#FF9E9E"), clampf(hit_flash * 4.0, 0.0, 1.0))
		var cx: float = base.x
		var cy: float = base.y - body_h * 0.48
		# Пуховые комочки по контуру.
		for i in range(10):
			var a: float = TAU * float(i) / 10.0
			_ellipse(canvas, Vector2(cx + cos(a) * body_w * 0.34, cy + sin(a) * body_h * 0.30), body_w * 0.20, body_h * 0.20, body_col)
		_ellipse(canvas, Vector2(cx, cy), body_w * 0.46, body_h * 0.45, body_col)
		# Светлое пузико.
		_ellipse(canvas, Vector2(cx, cy + body_h * 0.14), body_w * 0.28, body_h * 0.24, cols["belly"] as Color)
		# Ушки-комочки.
		_ellipse(canvas, Vector2(cx - body_w * 0.28, top_y + body_h * 0.10), body_w * 0.14, body_h * 0.13, body_col)
		_ellipse(canvas, Vector2(cx + body_w * 0.28, top_y + body_h * 0.10), body_w * 0.14, body_h * 0.13, body_col)
		# Крупные глаза с бегающими зрачками.
		var eye_y: float = cy - body_h * 0.12
		var eye_dx: float = body_w * 0.18
		var eye_r: float = body_w * 0.145
		var px: float = sin(t * 1.65) * eye_r * 0.38 + fdir.x * eye_r * 0.22
		var py: float = cos(t * 1.23) * eye_r * 0.26 + fdir.y * eye_r * 0.22
		for side_i in range(2):
			var ex: float = cx + (-eye_dx if side_i == 0 else eye_dx)
			canvas.draw_circle(Vector2(ex, eye_y), eye_r * 1.12, dark_col)
			canvas.draw_circle(Vector2(ex, eye_y), eye_r, Color("#F8FBFF"))
			canvas.draw_circle(Vector2(ex + px, eye_y + py), eye_r * 0.52, Color("#18222E"))
			canvas.draw_circle(Vector2(ex + px - eye_r * 0.16, eye_y + py - eye_r * 0.18), eye_r * 0.18, Color("#FFFFFF"))
		# Беззубая улыбка и румянец.
		canvas.draw_arc(Vector2(cx, cy + body_h * 0.06), body_w * 0.15, 0.22, PI - 0.22, 12, dark_col, 2.2 * sc, true)
		canvas.draw_circle(Vector2(cx - body_w * 0.33, cy + body_h * 0.04), body_w * 0.055, Color(1.0, 0.55, 0.58, 0.35))
		canvas.draw_circle(Vector2(cx + body_w * 0.33, cy + body_h * 0.04), body_w * 0.055, Color(1.0, 0.55, 0.58, 0.35))
		# Маленькие лапки-подпорки.
		_ellipse(canvas, Vector2(cx - body_w * 0.18, base.y - body_h * 0.03), body_w * 0.13, body_h * 0.07, dark_col)
		_ellipse(canvas, Vector2(cx + body_w * 0.18, base.y - body_h * 0.03), body_w * 0.13, body_h * 0.07, dark_col)
	# Аксессуары героя поверх тела: голубой шарфик Соболя / повязка Персика.
	var acc: Color = cols["accent"] as Color
	var light_col: Color = acc.lightened(0.55)
	light_col.a = 0.6
	var neck_y: float = base.y - body_h * 0.40
	if hid == "izumi":
		canvas.draw_line(Vector2(base.x - body_w * 0.34, neck_y), Vector2(base.x + body_w * 0.34, neck_y), acc, maxf(4.0, 6.0 * sc), true)
		var tail_x: float = base.x + body_w * 0.24
		var tail_sw: float = sin(t * 4.0) * 4.0 * sc
		canvas.draw_line(Vector2(tail_x, neck_y), Vector2(tail_x + 10.0 * sc + tail_sw, neck_y + 18.0 * sc), acc.darkened(0.12), maxf(3.0, 4.5 * sc), true)
		canvas.draw_line(Vector2(base.x - body_w * 0.34, neck_y), Vector2(base.x + body_w * 0.34, neck_y), light_col, maxf(1.2, 1.8 * sc), true)
	else:
		var band_y: float = top_y + body_h * 0.30
		canvas.draw_line(Vector2(base.x - body_w * 0.33, band_y), Vector2(base.x + body_w * 0.33, band_y), acc, maxf(4.0, 5.4 * sc), true)
		canvas.draw_line(Vector2(base.x - body_w * 0.33, band_y), Vector2(base.x + body_w * 0.33, band_y), light_col, maxf(1.0, 1.5 * sc), true)
		var knot: Vector2 = Vector2(base.x - body_w * 0.36, band_y)
		canvas.draw_line(knot, knot + Vector2(-10.0 * sc, 14.0 * sc + sin(t * 4.5) * 4.0 * sc), acc.darkened(0.1), maxf(3.0, 4.0 * sc), true)
		canvas.draw_circle(knot, maxf(2.5, 3.6 * sc), acc.lightened(0.15))


## Комната выбора героя: Соболь — окно и карта на стене, Персик — фонарик и подушки.
static func draw_room(canvas: CanvasItem, area: Rect2, hero_id: String, t: float) -> void:
	var hid: String = "akari" if hero_id == "akari" else "izumi"
	var r: Rect2 = area
	_box(canvas, r, 16, Color("#14161C"))
	var floor_y: float = r.position.y + r.size.y * 0.68
	if hid == "izumi":
		# Прохладная комнатa Соболя: большое окно с морем и карта Первого моря.
		canvas.draw_rect(Rect2(r.position.x, floor_y, r.size.x, r.end.y - floor_y), Color("#101822"))
		canvas.draw_line(Vector2(r.position.x, floor_y), Vector2(r.end.x, floor_y), Color("#232B38"), 2.0, true)
		for i in range(1, 5):
			var px: float = r.position.x + r.size.x * float(i) / 5.0
			canvas.draw_line(Vector2(px, floor_y), Vector2(px - 12.0, r.end.y), Color("#1A2430"), 1.5, true)
		var win: Rect2 = Rect2(r.position.x + r.size.x * 0.10, r.position.y + r.size.y * 0.10, r.size.x * 0.34, r.size.y * 0.36)
		_box(canvas, win, 8, Color("#1B3550"))
		var glass: Rect2 = Rect2(win.position.x + 5.0, win.position.y + 5.0, win.size.x - 10.0, win.size.y - 10.0)
		_box(canvas, glass, 6, Color("#3E7FB5"))
		# Море и облака за окном.
		canvas.draw_rect(Rect2(glass.position.x, glass.position.y + glass.size.y * 0.62, glass.size.x, glass.size.y * 0.38), Color("#1E96D6"))
		var wave_x: float = glass.position.x + fposmod(t * 14.0, glass.size.x)
		canvas.draw_line(Vector2(wave_x - 16.0, glass.position.y + glass.size.y * 0.70), Vector2(wave_x + 16.0, glass.position.y + glass.size.y * 0.70), Color("#EBF8FF"), 2.0, true)
		canvas.draw_circle(Vector2(glass.position.x + glass.size.x * 0.72, glass.position.y + glass.size.y * 0.24), glass.size.y * 0.12, Color("#EAF3FF"))
		canvas.draw_line(Vector2(win.get_center().x, win.position.y + 4.0), Vector2(win.get_center().x, win.end.y - 4.0), Color("#101822"), 3.0, true)
		canvas.draw_line(Vector2(win.position.x + 4.0, win.get_center().y), Vector2(win.end.x - 4.0, win.get_center().y), Color("#101822"), 3.0, true)
		# Карта на стене.
		var map: Rect2 = Rect2(r.position.x + r.size.x * 0.56, r.position.y + r.size.y * 0.12, r.size.x * 0.36, r.size.y * 0.30)
		_box(canvas, map, 8, Color("#C9AE82"))
		_box(canvas, Rect2(map.position.x + 6.0, map.position.y + 6.0, map.size.x - 12.0, map.size.y - 12.0), 6, Color("#E4D0A4"))
		canvas.draw_circle(Vector2(map.position.x + map.size.x * 0.28, map.position.y + map.size.y * 0.40), 7.0, Color("#4C8FB8"))
		canvas.draw_circle(Vector2(map.position.x + map.size.x * 0.58, map.position.y + map.size.y * 0.60), 5.0, Color("#6BA36A"))
		canvas.draw_circle(Vector2(map.position.x + map.size.x * 0.78, map.position.y + map.size.y * 0.34), 6.0, Color("#D1784A"))
		canvas.draw_dashed_line(Vector2(map.position.x + map.size.x * 0.28, map.position.y + map.size.y * 0.40), Vector2(map.position.x + map.size.x * 0.58, map.position.y + map.size.y * 0.60), Color("#7A3B2A"), 2.0, 5.0)
		canvas.draw_dashed_line(Vector2(map.position.x + map.size.x * 0.58, map.position.y + map.size.y * 0.60), Vector2(map.position.x + map.size.x * 0.78, map.position.y + map.size.y * 0.34), Color("#7A3B2A"), 2.0, 5.0)
		# Холодный синий акцент.
		canvas.draw_circle(Vector2(r.position.x + r.size.x * 0.86, r.position.y + r.size.y * 0.78), 10.0, Color("#3FB4F0"))
	else:
		# Тёплая комната Персика: фонарик и подушки.
		canvas.draw_rect(Rect2(r.position.x, floor_y, r.size.x, r.end.y - floor_y), Color("#1E1718"))
		canvas.draw_line(Vector2(r.position.x, floor_y), Vector2(r.end.x, floor_y), Color("#3A2A28"), 2.0, true)
		for i in range(1, 5):
			var px2: float = r.position.x + r.size.x * float(i) / 5.0
			canvas.draw_line(Vector2(px2, floor_y), Vector2(px2 + 12.0, r.end.y), Color("#2A1F1E"), 1.5, true)
		# Подвесной фонарик со светящимся ореолом.
		var lamp: Vector2 = Vector2(r.position.x + r.size.x * 0.22, r.position.y + r.size.y * 0.16)
		canvas.draw_line(Vector2(lamp.x, r.position.y), lamp, Color("#6C5A54"), 2.0, true)
		var glow: Color = Color("#FFD58A")
		glow.a = 0.16 + 0.05 * sin(t * 3.0)
		canvas.draw_circle(lamp + Vector2(0.0, 12.0), r.size.x * 0.22, glow)
		_box(canvas, Rect2(lamp.x - 12.0, lamp.y - 2.0, 24.0, 28.0), 8, Color("#FFC56B"))
		canvas.draw_circle(lamp + Vector2(0.0, 11.0), 6.0, Color("#FFF4D0"))
		# Гирлянда-огоньки.
		for i in range(5):
			var gx: float = r.position.x + r.size.x * (0.46 + 0.11 * float(i))
			var gy: float = r.position.y + r.size.y * 0.16 + sin(t * 2.0 + float(i)) * 3.0
			canvas.draw_circle(Vector2(gx, gy), 4.0, Color("#FF8B72") if i % 2 == 0 else Color("#FFD58A"))
		# Подушки на полу.
		_ellipse(canvas, Vector2(r.position.x + r.size.x * 0.18, r.end.y - 18.0), 44.0, 18.0, Color("#C95C56"))
		_ellipse(canvas, Vector2(r.position.x + r.size.x * 0.34, r.end.y - 14.0), 38.0, 16.0, Color("#E88978"))
		_ellipse(canvas, Vector2(r.position.x + r.size.x * 0.84, r.end.y - 20.0), 42.0, 18.0, Color("#D97062"))
		_ellipse(canvas, Vector2(r.position.x + r.size.x * 0.82, r.end.y - 32.0), 25.0, 14.0, Color("#FFB3A0"))
		canvas.draw_circle(Vector2(r.position.x + r.size.x * 0.86, r.position.y + r.size.y * 0.76), 11.0, Color("#FF7B6B"))
	# Чубрик в комнате (руки видны — слот [1] «Борьба» выбран по умолчанию).
	var base: Vector2 = Vector2(r.position.x + r.size.x * 0.5, r.end.y - 26.0)
	draw_chubrik(canvas, base, 2.15, hid, Vector2(0.0, 1.0), t, "fight", 0, 0.0, 0.3, 0.0, 1)
