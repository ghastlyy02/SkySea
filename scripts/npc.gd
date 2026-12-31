class_name Npc
extends Node2D

## Процедурный NPC: торговцы, квестодатели, учитель техник, Крутильщик плодов и Home Point.

var game: SkySeaMain
var npc_id: String = ""
var display_name: String = "NPC"
var role: String = "quest"
var island_id: String = ""
var bob_time: float = 0.0
var base_color: Color = Color("#0B67A3")
var _label_sb: StyleBoxFlat = null


## Спящий режим для NPC дальше 1650 px: без отрисовки и без тиков.
func set_sleeping(sleeping: bool) -> void:
	var want_vis: bool = not sleeping
	if visible != want_vis:
		visible = want_vis
	if is_physics_processing() == sleeping:
		set_physics_process(not sleeping)
	if is_processing() == sleeping:
		set_process(not sleeping)


func setup(main_ref: SkySeaMain, data: Dictionary, island: Dictionary) -> void:
	game = main_ref
	npc_id = String(data.get("id", "npc"))
	display_name = String(data.get("name", "NPC"))
	role = String(data.get("role", "quest"))
	island_id = String(island.get("id", ""))
	base_color = _role_color()
	z_index = 2
	bob_time = 0.0
	set_process(false)
	queue_redraw()


func _role_color() -> Color:
	match role:
		"boat":
			return Color("#147A9E")
		"fruit_spinner":
			return Color("#D9782D")
		"technique_teacher":
			return Color("#5B66C9")
		"weapon_merchant":
			return Color("#A44A3F")
		"fruit_merchant":
			return Color("#3C9A61")
		"home_point":
			return Color("#8CCBFF")
		"arena":
			return Color("#B35935")
		"sword_dealer":
			return Color("#5E5A7A")
		"recruiter":
			return Color("#7CE8FF")
		_:
			return Color("#4C7FA6")


func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	draw_circle(center, minf(rx, ry), color)
	if rx > ry * 1.12:
		var off: float = rx - ry
		for i in range(1, 4):
			var t: float = float(i) / 4.0
			var x: float = off * t
			var r2: float = ry * sqrt(maxf(0.0, 1.0 - t * t))
			if r2 > 0.5:
				draw_circle(center + Vector2(x, 0.0), r2, color)
				draw_circle(center - Vector2(x, 0.0), r2, color)


func _draw() -> void:
	var pal: Dictionary = WorldData.palette()
	var bob: float = sin(bob_time * 2.2 + float(npc_id.hash() % 7)) * 1.8
	var shadow: Color = pal["shadow"]
	_ellipse(Vector2(0, 16), 22, 9, Color(shadow.r, shadow.g, shadow.b, shadow.a * 0.65))
	# Тело и голова
	_ellipse(Vector2(0, 2 + bob), 16, 21, base_color)
	draw_circle(Vector2(0, -22 + bob), 12.0, Color("#F2C9A0"))
	draw_circle(Vector2(-4, -24 + bob), 1.8, Color("#1A2632"))
	draw_circle(Vector2(4, -24 + bob), 1.8, Color("#1A2632"))
	if role == "boat":
		draw_line(Vector2(-18, -30 + bob), Vector2(18, -30 + bob), Color("#F4FBFF"), 3.0, false)
		draw_line(Vector2(-18, -30 + bob), Vector2(0, -45 + bob), Color("#F4FBFF"), 3.0, false)
		draw_line(Vector2(18, -30 + bob), Vector2(0, -45 + bob), Color("#F4FBFF"), 3.0, false)
		draw_line(Vector2(22, -2 + bob), Vector2(22, 18 + bob), Color("#E8F4FF"), 2.5, false)
		draw_arc(Vector2(22, 18 + bob), 7.0, 0.0, PI, 8, Color("#E8F4FF"), 2.5, false)
	elif role == "fruit_spinner":
		draw_circle(Vector2(0, -22 + bob), 12.0, Color("#C96A28"))
		draw_circle(Vector2(0, -22 + bob), 7.0, Color("#FFE0A8"))
		draw_circle(Vector2(-14, 0 + bob), 5.0, Color("#F2A93B"))
		draw_circle(Vector2(14, 0 + bob), 5.0, Color("#F2A93B"))
	elif role == "technique_teacher":
		draw_rect(Rect2(-16, 0 + bob, 32, 18), Color("#D8E8FF"))
		draw_line(Vector2(-16, 2 + bob), Vector2(0, -6 + bob), Color("#D8E8FF"), 4.0, false)
		draw_line(Vector2(16, 2 + bob), Vector2(0, -6 + bob), Color("#D8E8FF"), 4.0, false)
		draw_line(Vector2(0, -6 + bob), Vector2(0, 12 + bob), Color("#7C8FE0"), 2.0, false)
	elif role == "weapon_merchant":
		draw_line(Vector2(13, -8 + bob), Vector2(25, -31 + bob), Color("#E8F4FF"), 3.0, false)
		draw_line(Vector2(19, -20 + bob), Vector2(29, -18 + bob), Color("#F2B84B"), 2.5, false)
	elif role == "fruit_merchant":
		draw_circle(Vector2(0, 0 + bob), 9.0, Color("#FF8A3D"))
		draw_circle(Vector2(-3, -3 + bob), 3.0, Color("#FFD59A"))
		draw_line(Vector2(1, -8 + bob), Vector2(5, -14 + bob), Color("#2E7D4F"), 2.5, false)
	elif role == "sword_dealer":
		# Скрещенные клинки на поясе и за спиной.
		draw_line(Vector2(-16, 14 + bob), Vector2(16, -20 + bob), Color("#E8F4FF"), 3.0, false)
		draw_line(Vector2(16, 14 + bob), Vector2(-16, -20 + bob), Color("#BFD6EA"), 3.0, false)
		draw_line(Vector2(-12, 2 + bob), Vector2(-19, 9 + bob), Color("#F2B84B"), 3.0, false)
		draw_line(Vector2(12, 2 + bob), Vector2(19, 9 + bob), Color("#F2B84B"), 3.0, false)
	elif role == "home_point":
		draw_arc(Vector2(0, 2 + bob), 26.0, 0.0, TAU, 14, Color("#8CCBFF"), 4.0, false)
		draw_circle(Vector2(0, 2 + bob), 9.0, Color("#FFFFFF"))
		draw_circle(Vector2(0, -26 + bob), 5.0, Color("#8CCBFF"))
	elif role in ["quest", "arena"]:
		draw_line(Vector2(-11, 0 + bob), Vector2(11, 0 + bob), Color("#FFFFFF"), 4.0, false)
		draw_line(Vector2(0, 0 + bob), Vector2(0, 20 + bob), Color("#FFFFFF"), 4.0, false)
	elif role == "recruiter":
		# Знак вербовщика: звёзда на груди и шейный знак.
		draw_line(Vector2(0, -10 + bob), Vector2(4, -2 + bob), Color("#F2B84B"), 3.0, false)
		draw_line(Vector2(4, -2 + bob), Vector2(0, 6 + bob), Color("#F2B84B"), 3.0, false)
		draw_line(Vector2(0, 6 + bob), Vector2(-4, -2 + bob), Color("#F2B84B"), 3.0, false)
		draw_line(Vector2(-4, -2 + bob), Vector2(0, -10 + bob), Color("#F2B84B"), 3.0, false)
		draw_line(Vector2(0, -10 + bob), Vector2(0, -6 + bob), Color("#F2B84B"), 3.0, false)
		draw_circle(Vector2(0, 12 + bob), 3.0, Color("#F2B84B"))
	# Маркер задания / особого NPC
	if role in ["quest", "arena", "fruit_spinner", "technique_teacher", "sword_dealer", "recruiter"]:
		var marker_col: Color = Color("#F2B84B")
		var marker_text: Color = Color("#3A2600")
		if role in ["quest", "arena"]:
			marker_col = pal["accent"] as Color
			marker_text = pal["on_accent"] as Color
		draw_circle(Vector2(0, -51 + sin(bob_time * 3.0) * 3.0), 11.0, marker_col)
		var f: Font = ThemeDB.fallback_font
		draw_string(f, Vector2(-11, -46 + sin(bob_time * 3.0) * 3.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 22.0, 18, marker_text)
	# Плашка с именем
	var label: String = display_name
	var fsize: int = 12
	var f2: Font = ThemeDB.fallback_font
	var text_w: float = f2.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize).x
	var box_w: float = clampf(text_w + 18.0, 68.0, 190.0)
	var box_rect: Rect2 = Rect2(-box_w * 0.5, -88.0, box_w, 22.0)
	if _label_sb == null:
		_label_sb = StyleBoxFlat.new()
		_label_sb.set_corner_radius_all(8)
	_label_sb.bg_color = pal["card"] as Color
	draw_style_box(_label_sb, box_rect)
	draw_string(f2, Vector2(box_rect.position.x, box_rect.position.y + 15.0), label, HORIZONTAL_ALIGNMENT_CENTER, box_w, fsize, pal["text"] as Color)
