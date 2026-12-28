class_name IslandView
extends Node2D

## Статический кэш острова: берег, песок, трава, дороги, домики, причал и декор
## рисуются один раз при создании (или при смене темы), а не каждый кадр.
## Узел размещается в центре острова, поэтому все локальные координаты
## отрисовки считаются от (0, 0).

var island: Dictionary = {}
var dark_mode: bool = false
var world_time: float = 0.0
var radius: float = 450.0


func setup(island_data: Dictionary, p_dark: bool) -> void:
	island = island_data.duplicate(true)
	var c: Vector2 = island_data.get("pos", Vector2.ZERO) as Vector2
	island["pos"] = Vector2.ZERO
	radius = float(island.get("radius", 450.0))
	position = c
	dark_mode = p_dark
	# Замороженное время: анимации (качание пальм, блики, фонтан) становятся статикой.
	world_time = 0.0
	visible = true
	set_process(false)
	set_physics_process(false)
	queue_redraw()


func set_dark_mode(p_dark: bool) -> void:
	if dark_mode == p_dark:
		return
	dark_mode = p_dark
	queue_redraw()


func cull_radius() -> float:
	return radius * 1.1 + 900.0


func _draw() -> void:
	if island.is_empty():
		return
	_draw_island(island, Rect2())


func _coast_radius(island: Dictionary, angle: float) -> float:
	var s: float = float(island.get("seed", 1.0))
	var r: float = float(island.get("radius", 450.0))
	var wob: float = 1.0 + 0.055 * sin(angle * 3.0 + s) + 0.04 * sin(angle * 5.0 - s * 1.7) + 0.022 * sin(angle * 9.0 + s * 0.7)
	return r * wob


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
	var dir: Vector2 = WorldData.dock_direction(island)
	# Мирная площадь (хаб): мощёный круг в центре острова
	var hub_r: float = float(island.get("hub_radius", 500.0))
	var plaza_col: Color = sand.lightened(0.12)
	plaza_col.a = 0.55
	_draw_ellipse_poly(c + Vector2(0.0, 10.0), hub_r * 0.92, hub_r * 0.82, plaza_col, 40)
	var plaza_in: Color = ground_light.lightened(0.25)
	plaza_in.a = 0.55
	_draw_ellipse_poly(c + Vector2(0.0, 6.0), hub_r * 0.78, hub_r * 0.68, plaza_in, 36)
	# Боевые поляны каждого типа врагов
	for gd in (island.get("enemy_glades", []) as Array):
		var g: Dictionary = gd as Dictionary
		var glade_pos: Vector2 = c + (g.get("pos", Vector2.ZERO) as Vector2)
		var glade_r: float = float(g.get("radius", 290.0))
		var gl_col: Color = ground_dark.darkened(0.08)
		gl_col.a = 0.5
		_draw_ellipse_poly(glade_pos + Vector2(0.0, 8.0), glade_r * 0.88, glade_r * 0.66, gl_col, 30)
		var gl_in: Color = ground_light
		gl_in.a = 0.35
		_draw_ellipse_poly(glade_pos, glade_r * 0.72, glade_r * 0.52, gl_in, 28)
	# Отдельная площадка босса
	var arena_info: Dictionary = island.get("boss_arena", {}) as Dictionary
	if not arena_info.is_empty():
		var boss_pos: Vector2 = c + (arena_info.get("pos", Vector2.ZERO) as Vector2)
		var boss_r: float = float(arena_info.get("radius", 250.0))
		_draw_ellipse_poly(boss_pos + Vector2(0.0, 12.0), boss_r, boss_r * 0.72, ground_dark.darkened(0.12), 36)
		_draw_ellipse_poly(boss_pos, boss_r * 0.86, boss_r * 0.60, sand.darkened(0.18), 34)
		var arena_ring: Color = pal["accent"] as Color
		arena_ring.a = 0.55
		draw_arc(boss_pos, boss_r * 0.62, 0.0, TAU, 36, arena_ring, 6.0, true)
	# Тропинки: хаб -> причал, поляны и арена босса
	var path_col: Color = ground_light.lightened(0.22)
	path_col.a = 0.62
	var path_core: Color = sand.lightened(0.18)
	path_core.a = 0.55
	for pa in (island.get("paths", []) as Array):
		var pts: PackedVector2Array = pa as PackedVector2Array
		if pts.size() < 2:
			continue
		var world_pts: PackedVector2Array = PackedVector2Array()
		for pt in pts:
			world_pts.append(c + pt)
		draw_polyline(world_pts, path_col, 58.0, true)
		draw_polyline(world_pts, path_core, 28.0, true)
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


func _prop_snowdrift(origin: Vector2, sc: float, shadow_col: Color) -> void:
	_draw_ellipse_poly(origin + Vector2(5.0, 8.0), 46.0 * sc, 16.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.3), 16)
	_draw_ellipse_poly(origin + Vector2(0.0, 2.0), 44.0 * sc, 19.0 * sc, Color("#EAF4FB"), 18)
	_draw_ellipse_poly(origin + Vector2(-6.0, -4.0), 30.0 * sc, 13.0 * sc, Color("#FFFFFF"), 16)
	_draw_ellipse_poly(origin + Vector2(14.0, 4.0), 20.0 * sc, 9.0 * sc, Color("#D5E6F2"), 14)


func _prop_bush(origin: Vector2, sc: float, shadow_col: Color) -> void:
	_draw_ellipse_poly(origin + Vector2(4.0, 6.0), 24.0 * sc, 9.0 * sc, Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_col.a * 0.35), 12)
	var base: Color = Color("#3E8F58")
	draw_circle(origin + Vector2(-11.0, -6.0) * sc, 14.0 * sc, base)
	draw_circle(origin + Vector2(10.0, -4.0) * sc, 13.0 * sc, base.darkened(0.08))
	draw_circle(origin + Vector2(0.0, -14.0) * sc, 16.0 * sc, base.lightened(0.14))
	draw_circle(origin + Vector2(-4.0, -18.0) * sc, 6.0 * sc, base.lightened(0.3))


func _prop_lava_crack(origin: Vector2, sc: float, _shadow_col: Color) -> void:
	var glow: Color = Color(1.0, 0.42, 0.17, 0.35)
	_draw_ellipse_poly(origin, 52.0 * sc, 16.0 * sc, glow, 16)
	var hot: Color = Color("#FF6A2B")
	var core: Color = Color("#FFD36E")
	var pts: Array[Vector2] = [
		origin + Vector2(-54.0, 2.0) * sc, origin + Vector2(-22.0, -7.0) * sc,
		origin + Vector2(2.0, 4.0) * sc, origin + Vector2(28.0, -5.0) * sc,
		origin + Vector2(56.0, 3.0) * sc
	]
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], hot, 5.0 * sc, true)
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], core, 1.8 * sc, true)
	draw_line(origin + Vector2(2.0, 4.0) * sc, origin + Vector2(14.0, 18.0) * sc, hot, 3.0 * sc, true)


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
		"snowdrift":
			_prop_snowdrift(origin, sc, shadow_col)
		"bush":
			_prop_bush(origin, sc, shadow_col)
		"lava_crack":
			_prop_lava_crack(origin, sc, shadow_col)
		_:
			_prop_rock(origin, sc, shadow_col)
