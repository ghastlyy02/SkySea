class_name SwordVisuals
extends RefCounted

## Единый процедурный рендерер 9 мечей для инвентаря и карточек товаров.
## Рисует только примитивами canvas (линии, круги, дуги, прямоугольники),
## без создания массивов и словарей в процессе отрисовки.


static func _p(center: Vector2, x: float, y: float, s: float, cs: float, sn: float) -> Vector2:
	return center + Vector2((x * cs - y * sn) * s, (x * sn + y * cs) * s)


static func _ln(canvas: CanvasItem, center: Vector2, x1: float, y1: float, x2: float, y2: float, s: float, cs: float, sn: float, col: Color, w: float) -> void:
	canvas.draw_line(_p(center, x1, y1, s, cs, sn), _p(center, x2, y2, s, cs, sn), col, maxf(1.0, w * s), false)


static func _dot(canvas: CanvasItem, center: Vector2, x: float, y: float, r: float, s: float, cs: float, sn: float, col: Color) -> void:
	canvas.draw_circle(_p(center, x, y, s, cs, sn), maxf(0.8, r * s), col)


static func _glow_line(canvas: CanvasItem, center: Vector2, x1: float, y1: float, x2: float, y2: float, s: float, cs: float, sn: float, col: Color, w: float) -> void:
	var g: Color = col
	g.a = 0.26
	_ln(canvas, center, x1, y1, x2, y2, s, cs, sn, g, w * 2.6)


static func draw_sword_icon(canvas: CanvasItem, sword_id: String, center: Vector2, size: float, time: float) -> void:
	if canvas == null:
		return
	var s: float = maxf(8.0, size) / 64.0
	var info: Dictionary = SwordData.sword(sword_id)
	var col: Color = info.get("color", Color("#E8F4FF")) as Color
	var rarity: String = String(info.get("rarity", "common"))
	var rcol: Color = SwordData.rarity_color(rarity)
	# Мягкий ореол редкости и светлая подложка без рамок.
	canvas.draw_circle(center + Vector2(0.0, 1.5 * s), 29.0 * s, Color(rcol.r, rcol.g, rcol.b, 0.18))
	canvas.draw_circle(center + Vector2(0.0, 1.0 * s), 23.0 * s, Color(1.0, 1.0, 1.0, 0.82))
	var sway: float = sin(time * 1.35 + float(sword_id.hash() % 19)) * 0.055
	var cs: float = cos(sway)
	var sn: float = sin(sway)
	var dark: Color = col.darkened(0.34)
	var light: Color = col.lightened(0.42)
	var gold: Color = Color("#E7B44A")
	var gold_d: Color = Color("#B07B22")
	var wood: Color = Color("#8C5A36")
	var steel: Color = Color("#93A7BA")
	var steel_d: Color = Color("#627488")
	match sword_id:
		"katana":
			# Ножны за спиной, изогнутый клинок, круглая цуба и обмотка рукояти.
			_ln(canvas, center, -19.0, 17.0, 7.0, -23.0, s, cs, sn, Color("#25384D"), 4.2)
			_ln(canvas, center, -19.0, 17.0, 7.0, -23.0, s, cs, sn, col, 1.4)
			_glow_line(canvas, center, -7.0, 9.0, 5.0, -10.0, s, cs, sn, light, 3.2)
			_ln(canvas, center, -7.0, 9.0, 5.0, -10.0, s, cs, sn, light, 3.2)
			_ln(canvas, center, 5.0, -10.0, 19.0, -27.0, s, cs, sn, light, 2.6)
			_dot(canvas, center, -9.0, 12.0, 5.2, s, cs, sn, gold)
			_dot(canvas, center, -9.0, 12.0, 2.3, s, cs, sn, gold_d)
			_ln(canvas, center, -11.0, 15.0, -21.0, 22.0, s, cs, sn, wood, 4.2)
			_ln(canvas, center, -13.0, 13.0, -18.0, 17.0, s, cs, sn, Color("#D9C2A0"), 0.9)
			_ln(canvas, center, -16.0, 16.0, -21.0, 20.0, s, cs, sn, Color("#D9C2A0"), 0.9)
			_ln(canvas, center, -21.0, 22.0, -28.0, 15.0, s, cs, sn, Color("#D95757"), 1.8)
			_ln(canvas, center, -21.0, 22.0, -25.0, 28.0, s, cs, sn, Color("#D95757"), 1.4)
		"cutlass":
			# Широкий изогнутый пиратский клинок и корзинчатая гарда.
			_glow_line(canvas, center, 19.0, 14.0, -15.0, -24.0, s, cs, sn, light, 3.0)
			_ln(canvas, center, 15.0, 10.0, 20.0, 15.0, s, cs, sn, col, 5.6)
			_ln(canvas, center, 20.0, 15.0, -11.0, -25.0, s, cs, sn, col, 4.8)
			_ln(canvas, center, -11.0, -25.0, -17.0, -22.0, s, cs, sn, light, 2.6)
			_ln(canvas, center, 4.0, 12.0, -8.0, 4.0, s, cs, sn, gold, 3.2)
			_ln(canvas, center, -8.0, 4.0, -12.0, 14.0, s, cs, sn, gold, 2.6)
			_ln(canvas, center, -8.0, 4.0, -15.0, 11.0, s, cs, sn, gold, 2.2)
			_ln(canvas, center, 8.0, 10.0, -8.0, 22.0, s, cs, sn, wood, 4.4)
			_dot(canvas, center, -10.0, 23.0, 3.6, s, cs, sn, gold)
			_ln(canvas, center, 17.0, 12.0, 12.0, 3.0, s, cs, sn, light, 1.2)
		"iron_mace":
			# Тяжёлый железный набалдашник с шипами и кожаной обмоткой.
			_ln(canvas, center, -15.0, 22.0, 7.0, -8.0, s, cs, sn, dark, 5.2)
			_ln(canvas, center, -15.0, 22.0, 7.0, -8.0, s, cs, sn, steel, 2.0)
			_ln(canvas, center, -10.0, 17.0, -17.0, 22.0, s, cs, sn, wood, 4.6)
			_ln(canvas, center, -12.0, 15.0, -15.0, 13.0, s, cs, sn, wood, 4.6)
			_dot(canvas, center, 9.0, -12.0, 10.4, s, cs, sn, steel_d)
			_dot(canvas, center, 9.0, -12.0, 8.2, s, cs, sn, steel)
			_dot(canvas, center, 7.0, -14.0, 3.2, s, cs, sn, light)
			for i in range(6):
				var a: float = TAU * float(i) / 6.0 + 0.35
				var dx: float = cos(a)
				var dy: float = sin(a)
				_ln(canvas, center, 9.0 + dx * 8.0, -12.0 + dy * 8.0, 9.0 + dx * 14.5, -12.0 + dy * 14.5, s, cs, sn, dark, 2.8)
			_dot(canvas, center, 9.0, -12.0, 3.2, s, cs, sn, gold_d)
		"triple_katana":
			# Три веерных клинка школы трёх лун.
			_glow_line(canvas, center, -7.0, 8.0, -7.0, -25.0, s, cs, sn, light, 2.6)
			_ln(canvas, center, -7.0, 8.0, -8.0, -26.0, s, cs, sn, light, 2.6)
			_ln(canvas, center, -7.0, 8.0, 2.0, -27.0, s, cs, sn, col, 2.8)
			_ln(canvas, center, -7.0, 8.0, 12.0, -24.0, s, cs, sn, dark, 2.8)
			_ln(canvas, center, 2.0, -27.0, 4.0, -20.0, s, cs, sn, light, 1.4)
			_ln(canvas, center, 12.0, -24.0, 13.0, -17.0, s, cs, sn, light, 1.4)
			_dot(canvas, center, -6.0, 10.0, 5.8, s, cs, sn, gold)
			_dot(canvas, center, -6.0, 10.0, 2.4, s, cs, sn, Color("#7C5AC4"))
			_ln(canvas, center, -8.0, 13.0, -16.0, 24.0, s, cs, sn, Color("#3A2A57"), 4.6)
			_ln(canvas, center, -11.0, 15.0, -15.0, 20.0, s, cs, sn, gold, 0.9)
			_ln(canvas, center, -13.0, 18.0, -16.0, 23.0, s, cs, sn, gold, 0.9)
			_dot(canvas, center, -17.0, 25.0, 2.8, s, cs, sn, gold)
		"twin_blades":
			# Два скрещённых лёгких клинка пустынных танцоров.
			_glow_line(canvas, center, -15.0, 19.0, 17.0, -20.0, s, cs, sn, light, 3.0)
			_ln(canvas, center, -14.0, 21.0, 18.0, -21.0, s, cs, sn, col, 3.4)
			_ln(canvas, center, 15.0, 21.0, -18.0, -21.0, s, cs, sn, light, 3.4)
			_ln(canvas, center, 18.0, -21.0, 20.0, -13.0, s, cs, sn, light, 1.6)
			_ln(canvas, center, -18.0, -21.0, -20.0, -13.0, s, cs, sn, light, 1.6)
			_ln(canvas, center, -8.0, 11.0, -15.0, 15.0, s, cs, sn, gold, 2.8)
			_ln(canvas, center, 8.0, 11.0, 15.0, 15.0, s, cs, sn, gold, 2.8)
			_ln(canvas, center, -14.0, 20.0, -21.0, 25.0, s, cs, sn, wood, 3.6)
			_ln(canvas, center, 14.0, 20.0, 21.0, 25.0, s, cs, sn, wood, 3.6)
			_dot(canvas, center, -22.0, 25.5, 2.4, s, cs, sn, gold)
			_dot(canvas, center, 22.0, 25.5, 2.4, s, cs, sn, gold)
		"pipe":
			# Стальная труба с коленом, фланцем и синим бликом.
			_ln(canvas, center, -18.0, 22.0, 10.0, -17.0, s, cs, sn, steel_d, 7.4)
			_ln(canvas, center, -18.0, 22.0, 10.0, -17.0, s, cs, sn, steel, 5.2)
			_ln(canvas, center, -16.0, 19.0, 5.0, -9.0, s, cs, sn, light, 1.5)
			_ln(canvas, center, 10.0, -17.0, 18.0, -11.0, s, cs, sn, steel_d, 7.4)
			_ln(canvas, center, 10.0, -17.0, 18.0, -11.0, s, cs, sn, col, 4.6)
			_dot(canvas, center, 19.0, -10.0, 5.2, s, cs, sn, steel_d)
			_dot(canvas, center, 19.0, -10.0, 2.2, s, cs, sn, col.darkened(0.25))
			_ln(canvas, center, -13.0, 17.0, -18.0, 21.0, s, cs, sn, Color("#B8573F"), 6.4)
			_ln(canvas, center, -11.0, 14.0, -16.0, 18.0, s, cs, sn, steel_d, 5.6)
			_dot(canvas, center, 6.0, -12.0, 1.6, s, cs, sn, Color("#4A5B6B"))
		"bo_staff":
			# Длинный боевой шест с громовыми наконечниками и кольцами.
			_glow_line(canvas, center, -19.0, 23.0, 18.0, -23.0, s, cs, sn, col, 3.4)
			_ln(canvas, center, -19.0, 23.0, 18.0, -23.0, s, cs, sn, wood, 4.2)
			_ln(canvas, center, -15.0, 18.0, -8.0, 10.0, s, cs, sn, gold, 2.2)
			_ln(canvas, center, -5.0, 6.0, 2.0, -2.0, s, cs, sn, gold, 2.2)
			_ln(canvas, center, 5.0, -7.0, 12.0, -16.0, s, cs, sn, gold, 2.2)
			_ln(canvas, center, 18.0, -23.0, 24.0, -18.0, s, cs, sn, col, 3.2)
			_ln(canvas, center, 22.0, -21.0, 17.0, -15.0, s, cs, sn, light, 2.4)
			_ln(canvas, center, -19.0, 23.0, -24.0, 18.0, s, cs, sn, col, 3.0)
			_ln(canvas, center, -22.0, 20.0, -17.0, 17.0, s, cs, sn, light, 2.2)
			_dot(canvas, center, 21.0, -21.0, 3.0, s, cs, sn, light)
			_dot(canvas, center, -19.0, 20.0, 2.6, s, cs, sn, col)
		"trident":
			# Трёхзубец повелителя глубин с кристальными остриями.
			_glow_line(canvas, center, -17.0, 24.0, 9.0, -12.0, s, cs, sn, col, 3.4)
			_ln(canvas, center, -17.0, 24.0, 9.0, -12.0, s, cs, sn, wood.darkened(0.15), 4.0)
			_ln(canvas, center, -15.0, 21.0, 6.0, -10.0, s, cs, sn, light, 1.1)
			_ln(canvas, center, 9.0, -12.0, 5.0, -22.0, s, cs, sn, col, 3.0)
			_ln(canvas, center, 9.0, -12.0, 14.0, -27.0, s, cs, sn, light, 3.0)
			_ln(canvas, center, 9.0, -12.0, 23.0, -19.0, s, cs, sn, col, 2.8)
			_ln(canvas, center, 14.0, -27.0, 11.0, -24.0, s, cs, sn, Color("#FFFFFF"), 1.4)
			_ln(canvas, center, 23.0, -19.0, 19.0, -15.5, s, cs, sn, Color("#FFFFFF"), 1.4)
			_ln(canvas, center, 5.0, -22.0, 7.0, -18.0, s, cs, sn, Color("#FFFFFF"), 1.2)
			_dot(canvas, center, 9.0, -12.0, 4.6, s, cs, sn, gold)
			_dot(canvas, center, 9.0, -12.0, 2.0, s, cs, sn, col.darkened(0.25))
			_dot(canvas, center, -18.0, 25.0, 3.0, s, cs, sn, gold)
		"spirit_blade":
			# Широкий светящийся духовный клинок с золотой гардой-крыльями.
			_glow_line(canvas, center, -8.0, 10.0, 16.0, -25.0, s, cs, sn, light, 5.0)
			_ln(canvas, center, -7.0, 11.0, 17.0, -26.0, s, cs, sn, light, 5.4)
			_ln(canvas, center, -3.0, 8.0, 14.0, -21.0, s, cs, sn, Color("#FFFFFF"), 1.6)
			_ln(canvas, center, 17.0, -26.0, 20.0, -16.0, s, cs, sn, col, 2.8)
			_ln(canvas, center, -9.0, 12.0, 2.0, 14.0, s, cs, sn, gold, 3.4)
			_ln(canvas, center, 2.0, 14.0, 8.0, 10.0, s, cs, sn, gold, 2.6)
			_ln(canvas, center, -9.0, 12.0, -17.0, 10.0, s, cs, sn, gold, 2.6)
			_ln(canvas, center, -8.0, 15.0, -18.0, 24.0, s, cs, sn, Color("#3E4C7A"), 4.2)
			_ln(canvas, center, -11.0, 17.0, -15.0, 21.0, s, cs, sn, gold, 0.9)
			_ln(canvas, center, -14.0, 21.0, -18.0, 24.0, s, cs, sn, gold, 0.9)
			_dot(canvas, center, -19.0, 25.0, 3.0, s, cs, sn, gold)
			# Искры духа вокруг клинка.
			var tw: float = 0.5 + 0.5 * sin(time * 3.2)
			_dot(canvas, center, -17.0, -8.0, 1.6 + tw, s, cs, sn, Color(1.0, 1.0, 1.0, 0.75))
			_dot(canvas, center, 21.0, 2.0, 1.4 + (1.0 - tw), s, cs, sn, Color("#FFE680"))
			_dot(canvas, center, -2.0, -23.0, 1.2 + tw * 0.8, s, cs, sn, Color("#E6FBFF"))
		_:
			_ln(canvas, center, -14.0, 20.0, 18.0, -20.0, s, cs, sn, col, 4.0)
			_ln(canvas, center, -7.0, 10.0, 7.0, 12.0, s, cs, sn, gold, 3.0)
			_ln(canvas, center, -8.0, 14.0, -17.0, 23.0, s, cs, sn, wood, 4.0)
