class_name VfxManager
extends Node2D

## Единый менеджер VFX Sable Fruits: жёсткий пул до 40 эффектов и 12 цифр урона.
## Все данные лежат в предвыделенных packed-массивах; _draw() не создаёт
## массивов и словарей. При пустом пуле _process автоматически отключается.
## Авторские спрайтшиты res://assets/vfx/ проигрываются через хромакей-загрузчик
## поверх/вместо процедурных эффектов.

const MAX_VFX := 40
const MAX_NUMBERS := 12
const MAX_SPRITES := 16
## Ограничение перерисовки слоя VFX: 30 Гц вместо каждого кадра (экономия GPU/CPU на телефоне).
const VFX_REDRAW_INTERVAL := 0.033
const SPRITE_DIR := "res://assets/vfx/"
const SPRITE_FRAME_COUNTS: Array[int] = [8, 6, 5, 4, 3, 2, 1, 12, 16]

const K_PARTICLE := 1
const K_RING := 2
const K_SLASH := 3
const K_BOLT := 4
const K_SHOCKWAVE := 5
const K_OBSIDIAN := 6
const K_INSTINCT := 7
const K_AFTERIMAGE := 8
const K_FRUIT_RING := 9
const K_SPARK := 10
const K_COMBO := 11
const K_CHEVRON := 12
const K_WIND_CONE := 13
const K_RIBBON := 14
const K_DASH_GHOST := 15
const K_PRESSURE := 16
const K_MELEE_RING := 17
const K_CRATER := 18
const K_CROSS_SPARK := 19
const K_FRUIT_SHAPE := 20
const K_DRAGON_JET := 21
const K_DRAGON_BEAM := 22
const K_DRAGON_RING := 23
const K_DRAGON_TETHER := 24
const K_DRAGON_DISC := 25
const K_DRAGON_METEOR := 26
const K_DRAGON_LIGHTNING := 27
const K_DRAGON_CLAW := 28
const K_DRAGON_SLASH := 29
const K_DRAGON_STAR := 30
const K_DRAGON_PORTAL := 31
const K_DRAGON_WINGS := 32
const K_DRAGON_VORTEX := 33
const K_DRAGON_PILLAR := 34
const K_DRAGON_PURPLE_BURST := 35

const CRESCENT_SEG := 10

var game: SkySeaMain = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var time: float = 0.0
var was_active: bool = false
var _redraw_accum: float = 0.0
var _font: Font = null

var _kind: PackedInt32Array = PackedInt32Array()
var _pos: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _pos2: PackedVector2Array = PackedVector2Array()
var _ang: PackedFloat32Array = PackedFloat32Array()
var _rad: PackedFloat32Array = PackedFloat32Array()
var _arc: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _lmax: PackedFloat32Array = PackedFloat32Array()
var _aux: PackedFloat32Array = PackedFloat32Array()
var _aux2: PackedFloat32Array = PackedFloat32Array()
var _style: PackedFloat32Array = PackedFloat32Array()
var _seed: PackedFloat32Array = PackedFloat32Array()
var _col: PackedColorArray = PackedColorArray()
var _next_vfx: int = 0

var _n_pos: PackedVector2Array = PackedVector2Array()
var _n_life: PackedFloat32Array = PackedFloat32Array()
var _n_lmax: PackedFloat32Array = PackedFloat32Array()
var _n_size: PackedFloat32Array = PackedFloat32Array()
var _n_vx: PackedFloat32Array = PackedFloat32Array()
var _n_col: PackedColorArray = PackedColorArray()
var _n_text: PackedStringArray = PackedStringArray()
var _next_num: int = 0
var _num_active: int = 0

# --- Предвыделенные буферы отрисовки (никаких аллокаций массивов в _draw) ---
var _poly_big: PackedVector2Array = PackedVector2Array()
var _tri_pts: PackedVector2Array = PackedVector2Array()
var _quad_pts: PackedVector2Array = PackedVector2Array()
var _half_pts: PackedVector2Array = PackedVector2Array()
var _fan_pts: PackedVector2Array = PackedVector2Array()
var _ribbon_pts: PackedVector2Array = PackedVector2Array()
var _oval_pts: PackedVector2Array = PackedVector2Array()
var _poly_big2: PackedVector2Array = PackedVector2Array()
var _bolt_pts: PackedVector2Array = PackedVector2Array()
var _chev_pts: PackedVector2Array = PackedVector2Array()
var _taper: PackedFloat32Array = PackedFloat32Array()
# --- Предвыделенные буферы дракона (без аллокаций в _draw) ---
var _dr_a: PackedVector2Array = PackedVector2Array()
var _dr_b: PackedVector2Array = PackedVector2Array()
var _dr_c: PackedVector2Array = PackedVector2Array()
var _dr_pts: PackedVector2Array = PackedVector2Array()
var _dr_pts2: PackedVector2Array = PackedVector2Array()
var _dr_ov: PackedVector2Array = PackedVector2Array()
var _dr_fill: PackedVector2Array = PackedVector2Array()
var _dr_portal: PackedVector2Array = PackedVector2Array()
var _dr_portal2: PackedVector2Array = PackedVector2Array()
var _dr_wing: PackedVector2Array = PackedVector2Array()
var _dr_wing2: PackedVector2Array = PackedVector2Array()

# --- Спрайтшиты VFX: пул из 16 Sprite2D, зелёный хромакей, двухслойные эффекты ---
var _sprites: Array[Sprite2D] = []
var _spr_tex: Array = []
var _spr_frames: PackedInt32Array = PackedInt32Array()
var _spr_life: PackedFloat32Array = PackedFloat32Array()
var _spr_lmax: PackedFloat32Array = PackedFloat32Array()
var _spr_scale: PackedFloat32Array = PackedFloat32Array()
var _spr_layer: PackedInt32Array = PackedInt32Array()
var _spr_tint: PackedColorArray = PackedColorArray()
var _spr_next: int = 0
var _spr_cache: Dictionary = {}
var _last_slot: String = ""
var _series_count: int = 0
var _series_timer: float = 0.0
var _in_fruit_vfx: bool = false


func _ready() -> void:
	_alloc_draw_buffers()
	_alloc_pools()
	_alloc_sprites()
	_font = ThemeDB.fallback_font


func _alloc_draw_buffers() -> void:
	_poly_big.resize(CRESCENT_SEG * 2 + 2)
	_poly_big2.resize(CRESCENT_SEG * 2 + 2)
	_bolt_pts.resize(6)
	_chev_pts.resize(3)
	_taper.resize(CRESCENT_SEG + 1)
	var tk: int = 0
	while tk <= CRESCENT_SEG:
		_taper[tk] = sin(float(tk) / float(CRESCENT_SEG) * PI)
		tk += 1
	_tri_pts.resize(3)
	_quad_pts.resize(4)
	_half_pts.resize(9)
	_fan_pts.resize(6)
	_ribbon_pts.resize(9)
	_oval_pts.resize(25)
	var dr_n: int = CRESCENT_SEG * 2 + 2
	_dr_a.resize(dr_n)
	_dr_b.resize(dr_n)
	_dr_c.resize(dr_n)
	_dr_pts.resize(16)
	_dr_pts2.resize(4)
	_dr_ov.resize(17)
	_dr_fill.resize(16)
	_dr_portal.resize(32)
	_dr_portal2.resize(17)
	_dr_wing.resize(8)
	_dr_wing2.resize(8)


func setup(main_ref: SkySeaMain) -> void:
	game = main_ref
	rng.randomize()
	if _kind.size() != MAX_VFX:
		_alloc_pools()
	if _poly_big.size() != CRESCENT_SEG * 2 + 2:
		_alloc_draw_buffers()
	_alloc_sprites()
	_cancel_sprites()
	_last_slot = ""
	_series_count = 0
	_series_timer = 0.0
	if _font == null:
		_font = ThemeDB.fallback_font
	set_process(false)
	visible = false


func _alloc_sprites() -> void:
	if _sprites.is_empty():
		var si: int = 0
		while si < MAX_SPRITES:
			var sp: Sprite2D = Sprite2D.new()
			sp.visible = false
			sp.centered = true
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			add_child(sp)
			_sprites.append(sp)
			si += 1
	_spr_tex.resize(MAX_SPRITES)
	_spr_frames.resize(MAX_SPRITES)
	_spr_life.resize(MAX_SPRITES)
	_spr_lmax.resize(MAX_SPRITES)
	_spr_scale.resize(MAX_SPRITES)
	_spr_layer.resize(MAX_SPRITES)
	_spr_tint.resize(MAX_SPRITES)
	var i: int = 0
	while i < MAX_SPRITES:
		_spr_tex[i] = null
		_spr_frames[i] = 0
		_spr_life[i] = 0.0
		_spr_lmax[i] = 1.0
		_spr_scale[i] = 1.0
		_spr_layer[i] = 0
		_spr_tint[i] = Color.WHITE
		_sprites[i].visible = false
		i += 1


func _cancel_sprites() -> void:
	var i: int = 0
	while i < _sprites.size():
		_spr_frames[i] = 0
		_spr_life[i] = 0.0
		if is_instance_valid(_sprites[i]):
			_sprites[i].visible = false
		i += 1
	_spr_next = 0


## Загрузка горизонтального спрайтшита res://assets/vfx/<id>_<slot>_<frames>f.png
## с вырезкой зелёного хромакея (excess = g - max(r,b)), despill и очисткой
## левого нижнего угла кадра. Результат кэшируется.
func _load_sheet(id: String, slot: int) -> Dictionary:
	var key: String = "%s_%d" % [id, slot]
	if _spr_cache.has(key):
		return _spr_cache[key] as Dictionary
	var result: Dictionary = {}
	for fc in SPRITE_FRAME_COUNTS:
		var path: String = "%s%s_%d_%df.png" % [SPRITE_DIR, id, slot, fc]
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path) as Texture2D
		if tex == null:
			continue
		var img: Image = tex.get_image()
		if img == null:
			continue
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var w: int = img.get_width()
		var h: int = img.get_height()
		if w <= 0 or h <= 0:
			continue
		var fw: int = maxi(1, w / fc)
		var bytes: PackedByteArray = img.get_data()
		var total: int = w * h
		var px: int = 0
		while px < total:
			var b: int = px * 4
			var r: int = bytes[b]
			var g: int = bytes[b + 1]
			var bl: int = bytes[b + 2]
			var mx: int = r if r > bl else bl
			var excess: int = g - mx
			if excess > 24:
				bytes[b + 3] = 0
			elif excess > 0:
				var ng: int = int(float(mx) * 1.05 + 4.0)
				if g > ng:
					bytes[b + 1] = ng
			px += 1
		# Очистка нижнего левого угла каждого кадра (x < fw*0.17, y > h*0.86).
		var clear_w: int = int(float(fw) * 0.17)
		var clear_y: int = int(float(h) * 0.86)
		for fi in range(fc):
			var x_start: int = fi * fw
			for y in range(clear_y, h):
				var row_b: int = y * w * 4
				for x in range(x_start, mini(w, x_start + clear_w)):
					bytes[row_b + x * 4 + 3] = 0
		img.set_data(w, h, false, Image.FORMAT_RGBA8, bytes)
		var frames: Array = []
		for fi in range(fc):
			var fimg: Image = Image.create(fw, h, false, Image.FORMAT_RGBA8)
			fimg.blit_rect(img, Rect2i(fi * fw, 0, fw, h), Vector2i.ZERO)
			frames.append(ImageTexture.create_from_image(fimg))
		result = {"frames": frames, "size": Vector2(fw, h)}
		break
	_spr_cache[key] = result
	return result


func _has_sheet(id: String, slot: int) -> bool:
	if id == "":
		return false
	return not _load_sheet(id, slot).is_empty()


func _play_sprite(id: String, slot: int, pos: Vector2, dir: Vector2, size: float, tint: Color, layer: int) -> void:
	if _sprites.is_empty() or not _has_sheet(id, slot):
		return
	var sheet: Dictionary = _load_sheet(id, slot)
	var frames: Array = sheet.get("frames", []) as Array
	if frames.is_empty():
		return
	var idx: int = _spr_next
	_spr_next = (_spr_next + 1) % MAX_SPRITES
	var sp: Sprite2D = _sprites[idx]
	if not is_instance_valid(sp):
		return
	var fsize: Vector2 = sheet.get("size", Vector2(64.0, 64.0)) as Vector2
	var base_sc: float = size / maxf(1.0, maxf(fsize.x, fsize.y))
	if layer == 1:
		base_sc *= 1.28
		sp.position = pos - dir * 10.0
		sp.rotation = dir.angle() + 0.10
	else:
		sp.position = pos
		sp.rotation = dir.angle()
	sp.scale = Vector2(base_sc, base_sc)
	var col: Color = tint
	if layer == 1:
		col = Color(tint.r * 1.1, tint.g * 1.1, tint.b * 1.1, tint.a * 0.55)
	sp.modulate = col
	sp.texture = frames[0] as Texture2D
	sp.visible = true
	sp.z_index = 1 if layer == 1 else 0
	_spr_tex[idx] = frames
	_spr_frames[idx] = frames.size()
	_spr_life[idx] = 0.0
	_spr_lmax[idx] = maxf(0.14, float(frames.size()) / 18.0)
	_spr_scale[idx] = base_sc
	_spr_layer[idx] = layer
	_spr_tint[idx] = col


## Двухслойный спрайтовый эффект: основной слой + усиливающий ореол-эхо.
func _play_sprite_layers(id: String, slot: int, pos: Vector2, dir: Vector2, size: float, color: Color) -> void:
	if id == "" or _sprites.is_empty() or not _has_sheet(id, slot):
		return
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	var grow: float = 1.0 + float(_series_count) * 0.06
	_play_sprite(id, slot, pos, d, size * grow, color, 0)
	_play_sprite(id, slot, pos - d * 8.0, d.rotated(0.08), size * grow, color, 1)


func register_series_hit() -> void:
	_series_count = mini(_series_count + 1, 8)
	_series_timer = 0.85


func series_damage_mult() -> float:
	return 1.0 + minf(0.45, float(_series_count) * 0.06)


func _alloc_pools() -> void:
	_kind.resize(MAX_VFX)
	_pos.resize(MAX_VFX)
	_vel.resize(MAX_VFX)
	_pos2.resize(MAX_VFX)
	_ang.resize(MAX_VFX)
	_rad.resize(MAX_VFX)
	_arc.resize(MAX_VFX)
	_life.resize(MAX_VFX)
	_lmax.resize(MAX_VFX)
	_aux.resize(MAX_VFX)
	_aux2.resize(MAX_VFX)
	_style.resize(MAX_VFX)
	_seed.resize(MAX_VFX)
	_col.resize(MAX_VFX)
	var i: int = 0
	while i < MAX_VFX:
		_kind[i] = 0
		_life[i] = 0.0
		_aux2[i] = 0.0
		_style[i] = 0.0
		i += 1
	_next_vfx = 0
	_n_pos.resize(MAX_NUMBERS)
	_n_life.resize(MAX_NUMBERS)
	_n_lmax.resize(MAX_NUMBERS)
	_n_size.resize(MAX_NUMBERS)
	_n_vx.resize(MAX_NUMBERS)
	_n_col.resize(MAX_NUMBERS)
	_n_text.resize(MAX_NUMBERS)
	i = 0
	while i < MAX_NUMBERS:
		_n_life[i] = 0.0
		_n_text[i] = ""
		i += 1
	_next_num = 0
	_num_active = 0


func _wake() -> void:
	if not is_processing():
		set_process(true)
	if not visible:
		visible = true
		_redraw_accum = 1.0
		queue_redraw()


func wake() -> void:
	_wake()


func _alloc_slot(k: int, p: Vector2, color: Color, radius: float, life: float) -> int:
	if _kind.size() != MAX_VFX:
		_alloc_pools()
	var tries: int = 0
	while tries < MAX_VFX and _kind[_next_vfx] != 0:
		_next_vfx = (_next_vfx + 1) % MAX_VFX
		tries += 1
	var idx: int = _next_vfx
	_next_vfx = (_next_vfx + 1) % MAX_VFX
	_kind[idx] = k
	_pos[idx] = p
	_pos2[idx] = p
	_vel[idx] = Vector2.ZERO
	_ang[idx] = 0.0
	_rad[idx] = radius
	_arc[idx] = 0.0
	_life[idx] = life
	_lmax[idx] = maxf(0.001, life)
	_aux[idx] = 0.0
	_aux2[idx] = 0.0
	_style[idx] = 0.0
	_seed[idx] = rng.randf_range(0.0, 10.0)
	_col[idx] = color
	return idx


func spawn_burst(pos: Vector2, color: Color, count: int = 12, speed: float = 220.0, radius: float = 4.5) -> void:
	_wake()
	var n: int = mini(count, 12)
	var i: int = 0
	while i < n:
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(speed * 0.35, speed)
		var life: float = rng.randf_range(0.28, 0.62)
		var idx: int = _alloc_slot(K_PARTICLE, pos + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0)), color, radius * rng.randf_range(0.65, 1.25), life)
		_vel[idx] = Vector2(cos(ang), sin(ang)) * spd
		i += 1


func spawn_spark(pos: Vector2, color: Color, radius: float = 3.2, life: float = 0.45) -> void:
	_wake()
	var ang: float = rng.randf_range(0.0, TAU)
	var idx: int = _alloc_slot(K_SPARK, pos, color, radius, life)
	_vel[idx] = Vector2(cos(ang), sin(ang)) * rng.randf_range(18.0, 52.0)
	_ang[idx] = ang


func spawn_ring(pos: Vector2, color: Color, radius: float = 130.0, life: float = 0.34) -> void:
	_wake()
	var idx: int = _alloc_slot(K_RING, pos, color, radius, life)
	_aux[idx] = 5.0


func _spawn_crescent(pos: Vector2, angle: float, color: Color, radius: float, arc: float, life: float, style_v: float = 0.0, thickness: float = 0.0) -> void:
	var idx: int = _alloc_slot(K_SLASH, pos, color, radius, life)
	_ang[idx] = angle
	_arc[idx] = arc
	_aux[idx] = thickness if thickness > 0.0 else maxf(5.0, radius * 0.05)
	_style[idx] = style_v


func spawn_slash(pos: Vector2, angle: float, color: Color, radius: float = 130.0, arc: float = 1.2, life: float = 0.22) -> void:
	_wake()
	_spawn_crescent(pos, angle, color, radius, arc, life, 0.0)
	if not _in_fruit_vfx and game != null and is_instance_valid(game) and game.player != null:
		var p_ref: Player = game.player
		var ak: String = p_ref.active_kind()
		var s_id: String = ""
		if ak == "sword" and p_ref.equipped_sword != "":
			s_id = p_ref.equipped_sword
		elif ak == "fruit_eaten" and p_ref.current_fruit != "":
			s_id = p_ref.current_fruit
		if s_id != "":
			var s_dir: Vector2 = Vector2(cos(angle), sin(angle))
			_play_sprite_layers(s_id, 0, pos, s_dir, radius * 1.15, color)


func spawn_bolt(from: Vector2, to: Vector2, color: Color, life: float = 0.24, width: float = 5.0) -> void:
	_wake()
	var idx: int = _alloc_slot(K_BOLT, from, color, width, life)
	_pos2[idx] = to


func spawn_shockwave(pos: Vector2, color: Color, radius: float = 180.0, life: float = 0.42) -> void:
	_wake()
	var idx: int = _alloc_slot(K_SHOCKWAVE, pos, color, radius, life)
	_aux[idx] = 7.0


func spawn_afterimage(pos: Vector2, facing: Vector2, color: Color, life: float = 0.26) -> void:
	_wake()
	var idx: int = _alloc_slot(K_AFTERIMAGE, pos, color, 17.0, life)
	_pos2[idx] = facing
	_aux[idx] = 0.0


func spawn_afterimage_pair(pos: Vector2, facing: Vector2, color: Color, spread: float = 30.0) -> void:
	var dir: Vector2 = facing
	if dir.length() < 0.05:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	spawn_afterimage(pos - dir * spread * 0.55 + perp * 5.0, dir, color, 0.30)
	spawn_afterimage(pos - dir * spread * 1.45 - perp * 5.0, dir, color, 0.22)


func spawn_obsidian_trail(pos: Vector2, color: Color = Color("#221733"), radius: float = 13.0, life: float = 0.36) -> void:
	_wake()
	var idx: int = _alloc_slot(K_OBSIDIAN, pos + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-3.0, 5.0)), color, radius, life)
	_aux[idx] = rng.randf_range(-0.3, 0.3)


func spawn_instinct_ring(pos: Vector2, color: Color, radius: float = 74.0, life: float = 0.34) -> void:
	_wake()
	var idx: int = _alloc_slot(K_INSTINCT, pos, color, radius, life)
	_aux[idx] = 4.5

func spawn_chevron_at(pos: Vector2, angle: float, color: Color, radius: float, life: float, style_v: float = 0.0) -> void:
	_wake()
	var idx: int = _alloc_slot(K_CHEVRON, pos, color, radius, life)
	_ang[idx] = angle
	_style[idx] = style_v


func _spawn_shape(pos: Vector2, color: Color, radius: float, life: float, style_id: int, variant: float = 0.0, angle: float = 0.0) -> void:
	_wake()
	var idx: int = _alloc_slot(K_FRUIT_SHAPE, pos, color, radius, life)
	_style[idx] = float(style_id)
	_aux2[idx] = variant
	_ang[idx] = angle


func _spawn_crater(pos: Vector2, color: Color, radius: float, life: float, angle: float, variant: float = 0.0) -> void:
	_wake()
	var idx: int = _alloc_slot(K_CRATER, pos, color, radius, life)
	_ang[idx] = angle
	_aux[idx] = variant


## Рывок Q: конус сжатого воздуха, 2 вложенных V-шеврона с белой кромкой,
## лента ветра, 3 гаснущих призрака с интервалом 0.035 с, веер пыли/брызг.
func spawn_dash(pos: Vector2, dir: Vector2, color: Color, radius: float = 96.0) -> void:
	_wake()
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	var ang: float = d.angle()
	# 1) Конус сжатого воздуха.
	var cone: int = _alloc_slot(K_WIND_CONE, pos + d * 8.0, color.lightened(0.35), radius * 1.28, 0.24)
	_ang[cone] = ang
	# 2) Два вложенных V-шеврона с белой кромкой (два слота со сдвигом вперёд).
	var ch1: int = _alloc_slot(K_CHEVRON, pos + d * 16.0, color, radius * 0.80, 0.25)
	_ang[ch1] = ang
	_style[ch1] = 0.0
	var ch2: int = _alloc_slot(K_CHEVRON, pos + d * 46.0, color.lightened(0.16), radius * 0.56, 0.21)
	_ang[ch2] = ang
	_style[ch2] = 0.0
	# 3) Лента ветра позади.
	var rib: int = _alloc_slot(K_RIBBON, pos - d * 10.0, color.lightened(0.5), radius * 1.06, 0.28)
	_ang[rib] = ang
	# 4) Три гаснущих призрака с интервалом 0.035 с.
	var gi: int = 0
	while gi < 3:
		var gpos: Vector2 = pos - d * (float(gi) * 12.0)
		var gh: int = _alloc_slot(K_DASH_GHOST, gpos, color, 20.0, 0.26)
		_pos2[gh] = d
		_aux2[gh] = 0.035 * float(gi + 1)
		gi += 1
	# 5) Веер пыли и брызг позади.
	var base_ang: float = ang + PI
	var count: int = 6
	var k: int = 0
	while k < count:
		var a: float = base_ang + (float(k) - float(count - 1) * 0.5) * 0.16 + rng.randf_range(-0.05, 0.05)
		var spd: float = rng.randf_range(120.0, 250.0)
		var idx: int = _alloc_slot(K_PARTICLE, pos + d * 6.0 + Vector2(cos(a), sin(a)) * 12.0, color.lightened(0.42), rng.randf_range(2.4, 4.4), rng.randf_range(0.22, 0.42))
		_vel[idx] = Vector2(cos(a), sin(a)) * spd
		k += 1


## Борьба: полусферы давления у кулака, концентрические кольца в точке попадания,
## 3-й удар — двойной кратер давления. Без следов клинка.
func spawn_melee_hit(pos: Vector2, dir: Vector2, color: Color, radius: float, third: bool, hit_pos: Vector2 = Vector2.INF) -> void:
	_wake()
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	var ang: float = d.angle()
	var hp: Vector2 = hit_pos if hit_pos != Vector2.INF else pos + d * radius * 0.62
	# Полусферы давления у кулака (цветная + белое ядро).
	var p1: int = _alloc_slot(K_PRESSURE, pos + d * 10.0, color, radius * (0.66 if third else 0.52), 0.20)
	_ang[p1] = ang
	_style[p1] = 0.0
	var p2: int = _alloc_slot(K_PRESSURE, pos + d * 18.0, Color("#FFFFFF"), radius * (0.42 if third else 0.32), 0.16)
	_ang[p2] = ang
	_style[p2] = 1.0
	# Концентрические кольца в точке попадания.
	var r1: int = _alloc_slot(K_MELEE_RING, hp, color, radius * (0.64 if third else 0.52), 0.26)
	_style[r1] = 0.0
	var r2: int = _alloc_slot(K_MELEE_RING, hp, color.lightened(0.28), radius * (0.50 if third else 0.40), 0.22)
	_style[r2] = 1.0
	var r3: int = _alloc_slot(K_MELEE_RING, hp, Color("#FFFFFF"), radius * 0.30, 0.17)
	_style[r3] = 2.0
	if third:
		# Двойной кратер давления на 3-м ударе.
		_spawn_crater(hp, color, radius * 0.92, 0.34, ang, 0.0)
		_spawn_crater(hp + d * radius * 0.24 + d.orthogonal() * 8.0, color.lightened(0.22), radius * 0.74, 0.30, ang + 0.35, 1.0)
	# Пыль/искры в точке удара (без следов клинка).
	var cnt: int = 8 if third else 4
	var k: int = 0
	while k < cnt:
		var a: float = ang + rng.randf_range(-0.9, 0.9)
		var spd: float = rng.randf_range(110.0, 230.0)
		var idx: int = _alloc_slot(K_PARTICLE, hp, color.lightened(0.30), rng.randf_range(2.0, 3.6), rng.randf_range(0.18, 0.34))
		_vel[idx] = Vector2(cos(a), sin(a)) * spd
		k += 1


func spawn_cross_spark(pos: Vector2, color: Color, radius: float = 28.0, life: float = 0.24) -> void:
	_wake()
	var idx: int = _alloc_slot(K_CROSS_SPARK, pos, color, radius, life)
	_ang[idx] = rng.randf_range(-0.35, 0.35)


## Уникальные Z/X эффекты для каждого из 9 мечей (катана, сабля, булава,
## тройная катана, парные клинки, труба, боевой шест, трезубец, духовный клинок).
func spawn_sword_skill_vfx(sword_id: String, slot: int, origin: Vector2, dir: Vector2, radius: float, color: Color) -> void:
	_wake()
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	var ang: float = d.angle()
	var perp: Vector2 = Vector2(-d.y, d.x)
	var rr: float = radius
	var sl: int = clampi(slot, 0, 1)
	var prev_in: bool = _in_fruit_vfx
	_in_fruit_vfx = true
	match sword_id:
		"katana":
			if sl == 0:
				# Волна клинка: длинный тонкий серп и росчерк ветра.
				_spawn_crescent(origin + d * 26.0, ang, Color("#FFFFFF"), rr * 1.12, 1.0, 0.28, 0.0, 6.0)
				_spawn_crescent(origin + d * 18.0, ang, color, rr * 0.94, 0.88, 0.24, 1.0, 5.0)
				spawn_bolt(origin + d * 16.0, origin + d * rr * 2.35, color, 0.26, 4.0)
				spawn_ring(origin + d * 28.0, color, rr * 0.62, 0.26)
			else:
				# Серия росы: два круговых серпа навстречу.
				_spawn_crescent(origin, ang, color, rr * 1.04, 3.05, 0.34, 0.0, 5.5)
				_spawn_crescent(origin, ang + PI * 0.74, Color("#FFFFFF"), rr * 0.90, 2.55, 0.30, 1.0, 4.5)
				spawn_ring(origin, color, rr * 0.80, 0.34)
				spawn_burst(origin, Color("#DFF6FF"), 8, 210.0, 3.0)
		"cutlass":
			if sl == 0:
				# Абордажный замах: широкая секира-серп с коротким выпадом.
				_spawn_crescent(origin + d * 22.0, ang, color, rr * 1.16, 2.10, 0.32, 0.0, 8.0)
				_spawn_crescent(origin + d * 16.0, ang, Color("#FFF3DC"), rr * 0.96, 1.70, 0.26, 1.0, 5.0)
				spawn_shockwave(origin + d * 16.0, color, rr * 1.05, 0.34)
				spawn_burst(origin + d * 72.0, color, 10, 220.0, 3.4)
			else:
				# Пиратский рывок: шлейф призраков и разрез в конечной точке.
				var tgt: Vector2 = origin + d * rr * 1.72
				var ai: int = 1
				while ai <= 4:
					spawn_afterimage(origin.lerp(tgt, float(ai) / 4.0), d, color, 0.24)
					ai += 1
				spawn_bolt(origin + d * 10.0, tgt, color, 0.22, 6.0)
				_spawn_crescent(tgt, ang, Color("#FFF3DC"), rr * 0.95, 1.25, 0.28, 0.0, 6.5)
				spawn_ring(tgt, color, rr * 0.62, 0.30)
				spawn_burst(tgt, color, 10, 230.0, 3.4)
		"iron_mace":
			if sl == 0:
				# Дробящий удар: тяжёлая короткая дуга и ударная волна.
				_spawn_crescent(origin + d * 20.0, ang, color, rr * 0.86, 1.35, 0.30, 0.0, 11.0)
				_spawn_crescent(origin + d * 16.0, ang, Color("#F4F7FB"), rr * 0.70, 1.05, 0.24, 1.0, 6.0)
				spawn_shockwave(origin + d * 18.0, color, rr * 0.96, 0.36)
				_spawn_crater(origin + d * rr * 0.74, color, rr * 0.62, 0.30, ang, 0.0)
				spawn_burst(origin + d * rr * 0.6, color, 8, 200.0, 3.6)
			else:
				# Землетрясение: двойной кратер в выбранной точке.
				var gp: Vector2 = origin + d * rr * 1.25
				_spawn_crater(gp, color, rr * 0.95, 0.42, ang, 0.0)
				_spawn_crater(gp + d * 26.0 + perp * 10.0, color.lightened(0.25), rr * 0.72, 0.36, ang + 0.4, 1.0)
				spawn_shockwave(gp, color, rr * 1.22, 0.46)
				spawn_ring(gp, color.lightened(0.2), rr * 0.68, 0.34)
				spawn_burst(gp, color, 14, 280.0, 4.0)
				spawn_afterimage(origin.lerp(gp, 0.45), d, color, 0.22)
		"triple_katana":
			if sl == 0:
				# Три луны: три расходящихся серпа.
				_spawn_crescent(origin + d * 22.0, ang - 0.34, Color("#FFFFFF"), rr * 1.02, 1.10, 0.30, 0.0, 5.5)
				_spawn_crescent(origin + d * 26.0, ang, color, rr * 1.10, 1.05, 0.28, 0.0, 6.0)
				_spawn_crescent(origin + d * 22.0, ang + 0.34, color.lightened(0.22), rr * 1.02, 1.10, 0.30, 0.0, 5.5)
				spawn_cross_spark(origin + d * rr * 0.82, color.lightened(0.4), 34.0, 0.26)
				spawn_burst(origin + d * 70.0, color, 10, 220.0, 3.2)
			else:
				# Танец клинков: четыре серпа по кругу и вихрь стали.
				_spawn_shape(origin, color, rr * 1.05, 0.50, 1, 0.0, ang)
				var q: int = 0
				while q < 4:
					_spawn_crescent(origin, ang + float(q) * PI * 0.5 + 0.4, color if q % 2 == 0 else Color("#FFFFFF"), rr * 0.94, 1.55, 0.34, 0.0, 5.5)
					q += 1
				spawn_ring(origin, color, rr * 1.12, 0.44)
				spawn_ring(origin, color.lightened(0.3), rr * 0.76, 0.36)
				spawn_burst(origin, color, 14, 270.0, 3.6)
		"twin_blades":
			if sl == 0:
				# Песчаный крест: два скрещённых серпа и металлические искры.
				_spawn_crescent(origin + d * 20.0, ang, color, rr * 1.02, 1.05, 0.26, 0.0, 5.5)
				_spawn_crescent(origin + d * 20.0, ang + PI * 0.5, Color("#FFF3D6"), rr * 1.02, 1.05, 0.28, 0.0, 5.5)
				spawn_cross_spark(origin + d * rr * 0.70, color.lightened(0.35), 32.0, 0.26)
				spawn_cross_spark(origin + d * rr * 0.42, Color("#FFFFFF"), 24.0, 0.22)
				spawn_burst(origin + d * 64.0, color, 10, 220.0, 3.2)
			else:
				# Мираж-рывок: длинный шлейф призраков и серп впереди.
				var tgt2: Vector2 = origin + d * rr * 1.90
				var ai2: int = 1
				while ai2 <= 5:
					spawn_afterimage(origin.lerp(tgt2, float(ai2) / 5.0), d, color if ai2 % 2 == 0 else color.lightened(0.25), 0.24)
					ai2 += 1
				_spawn_crescent(tgt2, ang, Color("#FFFFFF"), rr * 0.90, 1.05, 0.27, 0.0, 5.5)
				spawn_ring(tgt2, color, rr * 0.58, 0.28)
				spawn_burst(tgt2, color, 9, 210.0, 3.2)
		"pipe":
			if sl == 0:
				# Таранный удар: узкий длинный пробой и тяговый шеврон.
				_spawn_crescent(origin + d * 30.0, ang, color, rr * 1.24, 0.46, 0.28, 0.0, 7.0)
				spawn_bolt(origin + d * 18.0 - perp * 14.0, origin + d * rr * 2.0 - perp * 14.0, color, 0.24, 4.0)
				spawn_bolt(origin + d * 18.0 + perp * 14.0, origin + d * rr * 2.0 + perp * 14.0, color.lightened(0.2), 0.24, 4.0)
				_spawn_crescent(origin + d * 12.0, ang, Color("#FFFFFF"), rr * 0.82, 0.34, 0.22, 1.0, 4.0)
				spawn_chevron_at(origin + d * 18.0, ang, color, rr * 0.62, 0.24, 0.0)
				spawn_burst(origin + d * 80.0, color, 10, 240.0, 3.4)
			else:
				# Громовой обух: кратер и небесные разряды в точке удара.
				var gp2: Vector2 = origin + d * rr * 1.35
				spawn_bolt(gp2 + Vector2(-46.0, -340.0), gp2, color.lightened(0.25), 0.28, 6.0)
				spawn_bolt(gp2 + Vector2(52.0, -300.0), gp2, color.lightened(0.4), 0.24, 4.5)
				_spawn_crater(gp2, color, rr * 0.90, 0.40, ang, 0.0)
				spawn_shockwave(gp2, color, rr * 1.18, 0.44)
				spawn_ring(gp2, color.lightened(0.25), rr * 0.64, 0.32)
				spawn_burst(gp2, color, 14, 270.0, 3.8)
		"bo_staff":
			if sl == 0:
				# Вертушка шеста: три серпа по кругу и вихрь.
				_spawn_shape(origin, color, rr * 1.02, 0.46, 1, 0.0, ang)
				var bsi: int = 0
				while bsi < 3:
					_spawn_crescent(origin, ang + float(bsi) * TAU / 3.0, color if bsi != 1 else Color("#FFFFFF"), rr * 0.94, 1.75, 0.34, 0.0, 5.5)
					bsi += 1
				spawn_ring(origin, color, rr * 1.08, 0.40)
				spawn_burst(origin, color, 12, 250.0, 3.4)
			else:
				# Небесный удар: дальний пробой с громами и ударной волной.
				var gp3: Vector2 = origin + d * rr * 1.85
				spawn_bolt(origin + d * 26.0, gp3, color, 0.28, 6.0)
				spawn_bolt(gp3 + Vector2(0.0, -340.0), gp3, color.lightened(0.35), 0.30, 5.0)
				spawn_chevron_at(origin + d * 20.0, ang, color, rr * 0.60, 0.24, 0.0)
				spawn_chevron_at(origin + d * 52.0, ang, color.lightened(0.2), rr * 0.46, 0.20, 0.0)
				spawn_shockwave(gp3, color, rr * 1.05, 0.40)
				_spawn_crater(gp3, color, rr * 0.72, 0.34, ang, 0.0)
				spawn_burst(gp3, color, 14, 260.0, 3.8)
		"trident":
			if sl == 0:
				# Прилив трезубца: три параллельных потока и серп-гребень.
				var toi: int = -1
				while toi <= 1:
					var off: Vector2 = perp * (float(toi) * 28.0)
					spawn_bolt(origin + d * 20.0 + off, origin + d * rr * 2.25 + off * 1.25, color if toi != 0 else Color("#FFFFFF"), 0.28, 5.0)
					toi += 1
				_spawn_crescent(origin + d * 28.0, ang, color, rr * 1.08, 0.92, 0.28, 0.0, 6.0)
				spawn_cross_spark(origin + d * rr * 0.72, color.lightened(0.4), 30.0, 0.24)
				spawn_ring(origin + d * 34.0, color, rr * 0.70, 0.28)
			else:
				# Водоворот: две воронки на концах и круговые волны.
				var gp4: Vector2 = origin + d * rr * 1.15
				_spawn_shape(origin, color, rr * 0.95, 0.54, 1, 0.0, ang)
				_spawn_shape(gp4, color.lightened(0.2), rr * 1.18, 0.54, 1, 1.0, ang + 1.4)
				_spawn_crescent(gp4, ang, Color("#FFFFFF"), rr * 1.02, 2.4, 0.36, 0.0, 5.5)
				spawn_ring(gp4, color, rr * 1.22, 0.46)
				spawn_ring(gp4, color.lightened(0.3), rr * 0.80, 0.38)
				spawn_burst(gp4, color, 16, 280.0, 3.8)
		"spirit_blade":
			if sl == 0:
				# Духовный разрез: гигантский двойной серп и лучи света.
				_spawn_crescent(origin + d * 34.0, ang, Color("#FFFFFF"), rr * 1.28, 0.95, 0.32, 0.0, 7.0)
				_spawn_crescent(origin + d * 20.0, ang, color, rr * 1.06, 1.25, 0.30, 1.0, 5.0)
				_spawn_shape(origin + d * 30.0, color, rr * 0.92, 0.38, 5, 0.0, ang)
				spawn_ring(origin + d * 30.0, color, rr * 0.76, 0.32)
				spawn_burst(origin + d * 80.0, color, 14, 260.0, 3.6)
			else:
				# Кара духов: столб энергии, кратер и небесный клинок.
				var gp5: Vector2 = origin + d * rr * 1.25
				spawn_bolt(gp5 + Vector2(0.0, -380.0), gp5, Color("#FFFFFF"), 0.34, 7.0)
				_spawn_shape(gp5, color, rr * 1.08, 0.48, 5, 1.0, ang)
				_spawn_crater(gp5, color, rr * 0.98, 0.42, ang, 0.0)
				spawn_shockwave(gp5, color, rr * 1.24, 0.46)
				spawn_ring(gp5, color.lightened(0.3), rr * 0.72, 0.36)
				spawn_burst(gp5, color, 16, 290.0, 4.0)
		_:
			_spawn_crescent(origin + d * 22.0, ang, color, rr, 1.3, 0.26, 0.0, 6.0)
			spawn_ring(origin, color, rr * 0.70, 0.28)
			spawn_burst(origin, color, 8, 200.0, 3.2)
	_in_fruit_vfx = prev_in
	if not prev_in and sword_id != "":
		_play_sprite_layers(sword_id, sl, origin + d * 24.0, d, rr * 1.45, color)


# ---------------------------------------------------------------------------
# VFX восточного дракона: все эффекты — предвыделенные буферы, AA выключен,
# до 8 частиц на эффект, три контрастных слоя (тёмный контур, багрово-оранжевое
# тело, жёлтое ядро).
# ---------------------------------------------------------------------------
const DR_OUTLINE := Color(0.165, 0.043, 0.047, 1.0)
const DR_BODY := Color(0.851, 0.227, 0.118, 1.0)
const DR_HI := Color(1.0, 0.478, 0.18, 1.0)
const DR_CORE := Color(1.0, 0.878, 0.4, 1.0)
const DR_PURPLE := Color(0.52, 0.30, 0.98, 1.0)
const DR_PURPLE_HI := Color(0.78, 0.66, 1.0, 1.0)
const DR_PURPLE_DEEP := Color(0.24, 0.10, 0.48, 1.0)
const DR_GOLD := Color(1.0, 0.82, 0.38, 1.0)


func spawn_dragon_jet(origin: Vector2, target: Vector2, width: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_JET, origin, Color("#FF7A2E"), width, life)
	_pos2[idx] = target


func spawn_dragon_beam(from: Vector2, to: Vector2, width: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_BEAM, from, Color("#FF7A2E"), width, life)
	_pos2[idx] = to


func spawn_dragon_ring(origin: Vector2, angle: float, radius: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_RING, origin, DR_CORE, radius, life)
	_ang[idx] = angle


func spawn_dragon_tether(origin: Vector2, target: Vector2, width: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_TETHER, origin, DR_HI, width, life)
	_pos2[idx] = target


func spawn_dragon_disc(pos: Vector2, color: Color, radius: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_DISC, pos, color, radius, life)
	_vel[idx] = Vector2(0.0, -1480.0)
	_ang[idx] = rng.randf_range(-0.25, 0.25)


func spawn_dragon_meteor(start: Vector2, end: Vector2, color: Color, radius: float, duration: float) -> void:
	_wake()
	var dur: float = maxf(0.12, duration)
	var idx: int = _alloc_slot(K_DRAGON_METEOR, start, color, radius, dur)
	_pos2[idx] = end
	_vel[idx] = (end - start) / dur
	_ang[idx] = _vel[idx].angle()


func spawn_dragon_lightning(origin: Vector2, height: float, width: float, life: float, color: Color = Color("#FFB04A")) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_LIGHTNING, origin, color, width, life)
	_aux[idx] = height


func spawn_dragon_claw(pos: Vector2, angle: float, radius: float, style_id: float, color: Color) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_CLAW, pos, color, radius, 0.30)
	_ang[idx] = angle
	_style[idx] = style_id
	_arc[idx] = style_id


func spawn_dragon_slash(pos: Vector2, angle: float, radius: float, width: float, life: float, color: Color = Color("#FF7A2E")) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_SLASH, pos, color, radius, life)
	_ang[idx] = angle
	_aux[idx] = width


func spawn_dragon_star(pos: Vector2, color: Color, radius: float, life: float) -> void:
	_wake()
	var ang: float = rng.randf_range(0.0, TAU)
	var idx: int = _alloc_slot(K_DRAGON_STAR, pos, color, radius, life)
	_vel[idx] = Vector2(cos(ang), sin(ang)) * rng.randf_range(140.0, 320.0)
	_ang[idx] = rng.randf_range(0.0, TAU)


## Небесный огненный портал трансформации Imperial Evolution (V): тёмный разлом
## в багрово-золотом кольце, раскрывается и закрывается за время жизни.
func spawn_dragon_portal(pos: Vector2, radius: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_PORTAL, pos, DR_HI, radius, life)
	_ang[idx] = rng.randf_range(-0.10, 0.10)


## Силуэт огненных крыльев, вспыхивающих за спиной в момент трансформации.
func spawn_dragon_wings(pos: Vector2, dir: Vector2, size: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_WINGS, pos, DR_HI, size, life)
	_ang[idx] = dir.angle()


## X East: огненный круговорот вокруг игрока — вращающиеся кольца-эллипсы
## и спиральные языки пламени, поднимающиеся вверх (воронка).
func spawn_dragon_vortex(pos: Vector2, radius: float, life: float, color: Color = DR_GOLD, sign_v: float = 1.0) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_VORTEX, pos, color, radius, life)
	_style[idx] = sign_v


## Вертикальный столб пламени/света (X-слам и C-кипящие вспышки).
func spawn_dragon_pillar(pos: Vector2, color: Color, height: float, width: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_PILLAR, pos, color, width, life)
	_aux[idx] = height


## C East финал: фиолетовый искрящийся взрыв — вспышка, кольца, облако,
## 16-лучевая звезда, ромбы-осколки и золотые искры.
func spawn_dragon_purple_burst(pos: Vector2, radius: float, life: float) -> void:
	_wake()
	var idx: int = _alloc_slot(K_DRAGON_PURPLE_BURST, pos, DR_PURPLE, radius, life)
	_style[idx] = 1.0


## Огненный кратер на поверхности (приземление Draconic Soar в East).
func spawn_dragon_crater(pos: Vector2, radius: float) -> void:
	_wake()
	_spawn_crater(pos, DR_HI, radius, 0.48, 0.0, 0.0)
	spawn_shockwave(pos, DR_BODY, radius * 1.55, 0.44)
	spawn_ring(pos, DR_CORE, radius * 0.85, 0.32)
	var k: int = 0
	while k < 6:
		var a: float = TAU * float(k) / 6.0 + 0.3
		var idx: int = _alloc_slot(K_PARTICLE, pos + Vector2(cos(a), sin(a)) * radius * 0.25, DR_CORE if k % 2 == 0 else DR_HI, 4.2, 0.42)
		_vel[idx] = Vector2(cos(a), sin(a) - 0.55) * rng.randf_range(210.0, 330.0)
		k += 1


func _draw_dragon_crescent(pos: Vector2, ang: float, rad: float, arc: float, thick: float, alpha: float, t: float, col: Color) -> void:
	var base_r: float = rad * (0.82 + 0.24 * t)
	var blade_w: float = thick * (1.0 - t * 0.35)
	var a: float = clampf(alpha, 0.0, 1.0)
	var n: int = CRESCENT_SEG
	var start: float = ang - arc * 0.5
	var extra: float = blade_w * 2.2
	var k: int = 0
	while k <= n:
		var th: float = start + arc * (float(k) / float(n))
		var cs: float = cos(th)
		var sn: float = sin(th)
		var tp: float = _taper[k]
		var ii: int = n + 1 + (n - k)
		# Тёмный контур (расширенный силуэт).
		var r_o: float = base_r + (extra + 3.0) * tp
		var r_i: float = base_r - (blade_w + 3.0) * tp
		_dr_a[k] = pos + Vector2(cs * r_o, sn * r_o)
		_dr_a[ii] = pos + Vector2(cs * r_i, sn * r_i)
		# Багрово-оранжевое тело.
		var rb_o: float = base_r + extra * 0.76 * tp
		var rb_i: float = base_r - blade_w * 0.74 * tp
		_dr_b[k] = pos + Vector2(cs * rb_o, sn * rb_o)
		_dr_b[ii] = pos + Vector2(cs * rb_i, sn * rb_i)
		# Ярко-жёлтое ядро вдоль внешней кромки.
		var rc_o: float = base_r + extra * 0.34 * tp
		var rc_i: float = base_r - blade_w * 0.04 * tp
		_dr_c[k] = pos + Vector2(cs * rc_o, sn * rc_o)
		_dr_c[ii] = pos + Vector2(cs * rc_i, sn * rc_i)
		k += 1
	draw_colored_polygon(_dr_a, Color(0.165, 0.043, 0.047, a * 0.90))
	draw_colored_polygon(_dr_b, Color(col.r, col.g, col.b, a * 0.94))
	draw_colored_polygon(_dr_c, Color(1.0, 0.878, 0.4, a * 0.96))


## Коготь M1 дракона как в референсе: широкое почти чёрное лезвие с огненной
## кромкой (оранжевый кант + жёлто-белая раскалённая линия) по внешней дуге.
## Три слоя за один проход тригонометрии, буферы _dr_a/_dr_b/_dr_c общие.
func _draw_dragon_claw_mark(pos: Vector2, ang: float, rad: float, arc: float, thick: float, alpha: float, t: float, col: Color) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	if a <= 0.004:
		return
	var base_r: float = rad * (0.78 + 0.24 * t)
	var blade_w: float = thick * (1.0 - t * 0.25)
	var n: int = CRESCENT_SEG
	var start: float = ang - arc * 0.5
	var extra: float = blade_w * 1.45
	var k: int = 0
	while k <= n:
		var th: float = start + arc * (float(k) / float(n))
		var cs: float = cos(th)
		var sn: float = sin(th)
		var tp: float = _taper[k]
		var ii: int = n + 1 + (n - k)
		var o_r: float = base_r + extra * tp
		# Тёмное тело когтя (почти чёрное, с багровым подтоном).
		_dr_a[k] = pos + Vector2(cs * o_r, sn * o_r)
		_dr_a[ii] = pos + Vector2(cs * (base_r - blade_w * 0.42 * tp), sn * (base_r - blade_w * 0.42 * tp))
		# Оранжево-красный кант по внешней кромке.
		_dr_b[k] = pos + Vector2(cs * o_r, sn * o_r)
		var m_r: float = base_r + extra * 0.30 * tp
		_dr_b[ii] = pos + Vector2(cs * m_r, sn * m_r)
		# Раскалённая жёлто-белая линия на самом краю.
		_dr_c[k] = pos + Vector2(cs * o_r, sn * o_r)
		var c_r: float = base_r + extra * 0.66 * tp
		_dr_c[ii] = pos + Vector2(cs * c_r, sn * c_r)
		k += 1
	draw_colored_polygon(_dr_a, Color(0.070, 0.034, 0.040, a * 0.95))
	draw_colored_polygon(_dr_b, Color(col.r * 1.0, col.g * 0.72, col.b * 0.46, a * 0.96))
	draw_colored_polygon(_dr_c, Color(1.0, 0.93, 0.56, a * 0.98))


func _draw_dragon_flame_cone(from: Vector2, to: Vector2, width: float, alpha: float, _t: float, phase: float) -> void:
	var diff: Vector2 = to - from
	var len_v: float = diff.length()
	if len_v < 1.0:
		return
	var d: Vector2 = diff / len_v
	var perp: Vector2 = Vector2(-d.y, d.x)
	var a: float = clampf(alpha, 0.0, 1.0)
	var flick: float = 0.86 + 0.14 * sin(time * 24.0 + phase)
	var w: float = width * flick
	var mid: Vector2 = from + d * len_v * 0.58
	# Три контрастных слоя: тёмный контур, багрово-оранжевое тело, жёлтое ядро.
	draw_line(from, mid, Color(0.165, 0.043, 0.047, a * 0.55), w * 2.05, false)
	draw_line(mid, to, Color(0.165, 0.043, 0.047, a * 0.40), w * 1.05, false)
	draw_line(from, mid, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, a * 0.92), w * 1.45, false)
	draw_line(mid, to, Color(DR_HI.r, DR_HI.g, DR_HI.b, a * 0.82), w * 0.78, false)
	draw_line(from, from + d * len_v * 0.82, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, a * 0.90), w * 0.52, false)
	# Языки пламени у острия (до 4 треугольников, без аллокаций).
	var ti: int = 0
	while ti < 3:
		var off: float = (float(ti) - 1.0) * w * 0.42
		var wob: float = sin(time * 19.0 + phase + float(ti) * 2.1) * w * 0.28
		var tip: Vector2 = to + d * w * (0.75 + 0.25 * sin(time * 22.0 + float(ti))) + perp * (off + wob)
		_tri_pts[0] = mid + perp * off
		_tri_pts[1] = to - d * w * 0.35 + perp * (off * 0.55)
		_tri_pts[2] = tip
		draw_colored_polygon(_tri_pts, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, a * (0.72 - float(ti) * 0.14)))
		ti += 1
	draw_circle(from, w * 0.95, Color(DR_HI.r, DR_HI.g, DR_HI.b, a * 0.55))
	draw_circle(from, w * 0.48, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, a * 0.88))


func _draw_dragon_lightning_shape(pos: Vector2, height: float, width: float, col: Color, alpha: float, t: float, seed_v: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0) * (1.0 - t * 0.15)
	var top_y: float = pos.y - height
	var n: int = 10
	var q: int = 0
	while q <= n:
		var f: float = float(q) / float(n)
		var zig: float = 0.0
		if q > 0 and q < n:
			zig = (1.0 if q % 2 == 0 else -1.0) * width * (0.75 + 0.35 * sin(seed_v * 3.1 + float(q) * 1.7))
		var jx: float = zig + sin(seed_v + float(q) * 2.3) * width * 0.35
		_dr_pts[q] = Vector2(pos.x + jx, top_y + height * f)
		q += 1
	# Хвост буфера сворачиваем в последнюю точку, чтобы полилиния не тянулась к старым данным.
	var pad_q: int = n + 1
	while pad_q < 16:
		_dr_pts[pad_q] = _dr_pts[n]
		pad_q += 1
	var wv: float = width * (1.0 - t * 0.35)
	draw_polyline(_dr_pts, Color(0.165, 0.043, 0.047, a * 0.82), wv * 2.35, false)
	draw_polyline(_dr_pts, Color(col.r * 0.92, col.g * 0.72, col.b * 0.62, a * 0.95), wv * 1.55, false)
	draw_polyline(_dr_pts, Color(1.0, 0.94, 0.62, a * 0.95), wv * 0.56, false)
	# Боковая ветвь.
	var bi: int = 0
	var from_pt: Vector2 = _dr_pts[4]
	while bi < 4:
		var bf: float = float(bi) / 3.0
		_dr_pts2[bi] = from_pt + Vector2(width * (2.2 + 1.4 * bf) + sin(seed_v + float(bi) * 3.0) * width, height * 0.10 * bf)
		bi += 1
	draw_polyline(_dr_pts2, Color(0.165, 0.043, 0.047, a * 0.7), wv * 1.5, false)
	draw_polyline(_dr_pts2, Color(1.0, 0.84, 0.42, a * 0.85), wv * 0.5, false)
	# Вспышка у земли.
	draw_circle(pos, width * 3.4, Color(col.r, col.g, col.b, a * 0.24))
	draw_arc(pos, width * (2.6 + 2.2 * t), 0.0, TAU, 12, Color(1.0, 0.9, 0.5, a * 0.72), 2.6 * (1.0 - t * 0.45), false)


func _draw_dragon_portal(pos: Vector2, rad: float, _life_ratio: float, t: float, tilt: float) -> void:
	var open: float = clampf(t / 0.22, 0.0, 1.0)
	var close: float = clampf((1.0 - t) / 0.24, 0.0, 1.0)
	var env: float = minf(open, close)
	if env <= 0.001:
		return
	var rx: float = rad * (0.55 + 0.45 * open)
	var ry: float = rx * 0.44
	var ct: float = cos(tilt)
	var st: float = sin(tilt)
	# Нисходящие лучи света из разлома.
	var ray_a: float = env * 0.20
	var rays: int = 0
	while rays < 3:
		var rf: float = float(rays) - 1.0
		var r0: Vector2 = pos + Vector2(rf * rx * 0.38, ry * 0.55)
		var r1: Vector2 = r0 + Vector2(rf * rx * 0.22, 250.0 + float(rays % 2) * 60.0)
		draw_line(r0, r1, Color(DR_HI.r, DR_HI.g, DR_HI.b, ray_a), 10.0, false)
		draw_line(r0, r1, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ray_a * 0.85), 4.0, false)
		rays += 1
	# Три слоя рваной огненной короны (расширение -> тело -> ядро).
	var layer: int = 0
	while layer < 3:
		var rmul: float = 1.34 if layer == 0 else (1.0 if layer == 1 else 0.74)
		var spike: float = 0.20 if layer == 0 else (0.15 if layer == 1 else 0.09)
		var rot: float = (0.9 if layer == 0 else (1.15 if layer == 1 else -0.8)) * time
		var k: int = 0
		while k < 32:
			var a: float = TAU * float(k) / 32.0 + rot
			var jag: float = 1.0 + (spike if k % 2 == 0 else -spike * 0.35) * (0.72 + 0.28 * sin(time * 7.0 + float(k) * 1.3))
			var lx: float = cos(a) * rx * rmul * jag
			var ly: float = sin(a) * ry * rmul * jag
			_dr_portal[k] = pos + Vector2(lx * ct - ly * st, lx * st + ly * ct)
			k += 1
		if layer == 0:
			draw_colored_polygon(_dr_portal, Color(DR_OUTLINE.r, DR_OUTLINE.g, DR_OUTLINE.b, env * 0.80))
		elif layer == 1:
			draw_colored_polygon(_dr_portal, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, env * 0.96))
		else:
			draw_colored_polygon(_dr_portal, Color(DR_HI.r, DR_HI.g, DR_HI.b, env * 0.96))
		layer += 1
	# Тёмный зев разлома и вращающиеся золотые кольца.
	var q: int = 0
	while q < 16:
		var va: float = TAU * float(q) / 16.0 + time * 1.5
		var vx: float = cos(va) * rx * 0.60
		var vy: float = sin(va) * ry * 0.60
		_dr_fill[q] = pos + Vector2(vx * ct - vy * st, vx * st + vy * ct)
		_dr_portal2[q] = _dr_fill[q]
		q += 1
	_dr_portal2[16] = _dr_portal2[0]
	draw_colored_polygon(_dr_fill, Color(0.035, 0.020, 0.030, env * 0.92))
	draw_polyline(_dr_portal2, Color(1.0, 0.62, 0.22, env * 0.92), 7.0, false)
	draw_polyline(_dr_portal2, Color(1.0, 0.90, 0.48, env * 0.96), 3.2, false)
	# Внешнее кольцо.
	q = 0
	while q < 16:
		var oa: float = -TAU * float(q) / 16.0 - time * 0.9
		var ox: float = cos(oa) * rx * 0.86
		var oy: float = sin(oa) * ry * 0.86
		_dr_portal2[q] = pos + Vector2(ox * ct - oy * st, ox * st + oy * ct)
		q += 1
	_dr_portal2[16] = _dr_portal2[0]
	draw_polyline(_dr_portal2, Color(DR_OUTLINE.r, DR_OUTLINE.g, DR_OUTLINE.b, env * 0.85), 10.0, false)
	draw_polyline(_dr_portal2, Color(DR_HI.r, DR_HI.g, DR_HI.b, env * 0.95), 5.6, false)
	draw_polyline(_dr_portal2, Color(1.0, 0.95, 0.72, env * 0.95), 2.2, false)
	# Пульс в центре.
	var pc: float = 0.5 + 0.5 * sin(time * 9.0)
	draw_circle(pos, rx * (0.10 + 0.03 * pc), Color(1.0, 0.90, 0.55, env * 0.85))


func _draw_dragon_wings(pos: Vector2, ang: float, size: float, _life_ratio: float, t: float) -> void:
	var env: float = clampf(t / 0.14, 0.0, 1.0) * clampf((1.0 - t) / 0.45, 0.0, 1.0)
	if env <= 0.001:
		return
	var spread: float = 0.42 + 0.58 * clampf(t / 0.28, 0.0, 1.0)
	var s: float = size * spread
	var tilt: float = sin(ang) * 0.16
	var ct: float = cos(tilt)
	var st: float = sin(tilt)
	var wing: int = -1
	while wing <= 1:
		var sg: float = float(wing)
		var p1x: float = sg * 0.34 * s
		var p1y: float = -0.32 * s
		var p2x: float = sg * 0.88 * s
		var p2y: float = -0.62 * s
		var p3x: float = sg * 0.70 * s
		var p3y: float = -0.26 * s
		var p4x: float = sg * 1.02 * s
		var p4y: float = -0.10 * s
		var p5x: float = sg * 0.70 * s
		var p5y: float = 0.06 * s
		var p6x: float = sg * 0.86 * s
		var p6y: float = 0.30 * s
		var p7x: float = sg * 0.30 * s
		var p7y: float = 0.20 * s
		_dr_wing[0] = pos + Vector2(-6.0 * st, 6.0 * ct)
		_dr_wing[1] = pos + Vector2(p1x * ct - p1y * st, p1x * st + p1y * ct)
		_dr_wing[2] = pos + Vector2(p2x * ct - p2y * st, p2x * st + p2y * ct)
		_dr_wing[3] = pos + Vector2(p3x * ct - p3y * st, p3x * st + p3y * ct)
		_dr_wing[4] = pos + Vector2(p4x * ct - p4y * st, p4x * st + p4y * ct)
		_dr_wing[5] = pos + Vector2(p5x * ct - p5y * st, p5x * st + p5y * ct)
		_dr_wing[6] = pos + Vector2(p6x * ct - p6y * st, p6x * st + p6y * ct)
		_dr_wing[7] = pos + Vector2(p7x * ct - p7y * st, p7x * st + p7y * ct)
		var wi: int = 0
		while wi < 8:
			_dr_wing[wi] = pos + (_dr_wing[wi] - pos) * 1.12
			wi += 1
		draw_colored_polygon(_dr_wing, Color(DR_OUTLINE.r, DR_OUTLINE.g, DR_OUTLINE.b, env * 0.86))
		wi = 0
		while wi < 8:
			_dr_wing[wi] = pos + (_dr_wing[wi] - pos) * (1.0 / 1.12)
			wi += 1
		draw_colored_polygon(_dr_wing, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, env * 0.95))
		# Внутреннее пламенное свечение крыла.
		var g1x: float = sg * 0.24 * s
		var g1y: float = -0.16 * s
		var g2x: float = sg * 0.62 * s
		var g2y: float = -0.40 * s
		var g3x: float = sg * 0.48 * s
		var g3y: float = -0.14 * s
		var g4x: float = sg * 0.68 * s
		var g4y: float = -0.03 * s
		var g5x: float = sg * 0.44 * s
		var g5y: float = 0.02 * s
		var g6x: float = sg * 0.54 * s
		var g6y: float = 0.17 * s
		var g7x: float = sg * 0.18 * s
		var g7y: float = 0.08 * s
		_dr_wing2[0] = pos + Vector2(0.0, 2.0)
		_dr_wing2[1] = pos + Vector2(g1x * ct - g1y * st, g1x * st + g1y * ct)
		_dr_wing2[2] = pos + Vector2(g2x * ct - g2y * st, g2x * st + g2y * ct)
		_dr_wing2[3] = pos + Vector2(g3x * ct - g3y * st, g3x * st + g3y * ct)
		_dr_wing2[4] = pos + Vector2(g4x * ct - g4y * st, g4x * st + g4y * ct)
		_dr_wing2[5] = pos + Vector2(g5x * ct - g5y * st, g5x * st + g5y * ct)
		_dr_wing2[6] = pos + Vector2(g6x * ct - g6y * st, g6x * st + g6y * ct)
		_dr_wing2[7] = pos + Vector2(g7x * ct - g7y * st, g7x * st + g7y * ct)
		draw_colored_polygon(_dr_wing2, Color(DR_HI.r, DR_HI.g, DR_HI.b, env * 0.78))
		# Костные спицы крыла.
		var tips: int = 0
		while tips < 3:
			var tx: float = p2x if tips == 0 else (p4x if tips == 1 else p6x)
			var ty: float = p2y if tips == 0 else (p4y if tips == 1 else p6y)
			var tp: Vector2 = pos + Vector2(tx * ct - ty * st, tx * st + ty * ct)
			draw_line(pos, tp, Color(DR_OUTLINE.r, DR_OUTLINE.g, DR_OUTLINE.b, env * 0.80), 4.4, false)
			draw_line(pos, tp, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, env * 0.94), 1.8, false)
			tips += 1
		wing += 2


## Уникальная хореография Z/X/C для каждого из 8 плодов
## (Вихрь, Разрез, Пламя, Лёд, Свет, Магма, Гром, Портал).
func spawn_fruit_vfx(fruit_id: String, slot: int, origin: Vector2, dir: Vector2, radius: float, color: Color) -> void:
	_wake()
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	var ang: float = d.angle()
	var perp: Vector2 = Vector2(-d.y, d.x)
	var sl: int = clampi(slot, 0, 2)
	var rr: float = radius * (1.0 + float(sl) * 0.22)
	var prev_in: bool = _in_fruit_vfx
	_in_fruit_vfx = true
	match fruit_id:
		"whirlwind":
			if sl == 0:
				# Z: вихрь вокруг бойца.
				_spawn_shape(origin, color, rr * 0.95, 0.40, 1, 0.0, ang)
				_spawn_crescent(origin, ang, color.lightened(0.25), rr * 0.92, 1.75, 0.30, 0.0, 5.5)
				_spawn_crescent(origin, ang + PI, color, rr * 0.78, 1.45, 0.26, 0.0, 4.5)
				spawn_ring(origin, color, rr * 1.05, 0.36)
				spawn_burst(origin, color, 8, 220.0, 3.6)
			elif sl == 1:
				# X: порыв — вихревые шевроны вперёд.
				spawn_chevron_at(origin + d * 18.0, ang, color, rr * 0.72, 0.26, 0.0)
				spawn_chevron_at(origin + d * 48.0, ang, color.lightened(0.2), rr * 0.54, 0.22, 0.0)
				_spawn_shape(origin + d * 74.0, color.lightened(0.15), rr * 0.86, 0.32, 1, 0.5, ang)
				spawn_ring(origin + d * 60.0, color, rr * 0.90, 0.32)
				spawn_burst(origin + d * 70.0, color, 12, 300.0, 3.6)
			else:
				# C: смерч — три восходящие воронки.
				_spawn_shape(origin, color, rr * 1.15, 0.56, 1, 0.0, ang)
				_spawn_shape(origin + d * 44.0 + perp * 18.0, color.lightened(0.2), rr * 0.82, 0.48, 1, 1.0, ang + 1.1)
				_spawn_shape(origin - d * 36.0 - perp * 16.0, color.lightened(0.1), rr * 0.74, 0.44, 1, -1.0, ang - 0.9)
				spawn_ring(origin, color, rr * 1.22, 0.42)
				spawn_burst(origin, color, 12, 260.0, 3.8)
		"slash":
			if sl == 0:
				# Z: быстрый разрез по дуге.
				_spawn_shape(origin + d * 20.0, color, rr * 0.80, 0.28, 2, 0.0, ang)
				_spawn_crescent(origin + d * 24.0, ang, Color("#FFFFFF"), rr, 1.18, 0.22, 0.0, 5.5)
				_spawn_crescent(origin + d * 16.0, ang, color, rr * 0.86, 0.96, 0.24, 1.0, 4.5)
				spawn_burst(origin + d * 34.0, color, 6, 190.0, 3.2)
			elif sl == 1:
				# X: перекрёстные лезвия вокруг цели.
				_spawn_crescent(origin + d * 16.0, ang, Color("#FFFFFF"), rr * 0.98, 1.05, 0.28, 0.0, 5.5)
				_spawn_crescent(origin + d * 16.0, ang + PI * 0.5, color, rr * 0.98, 1.05, 0.30, 0.0, 5.5)
				_spawn_shape(origin + d * 16.0, color.lightened(0.15), rr * 0.74, 0.30, 2, 1.0, ang)
				spawn_cross_spark(origin + d * rr * 0.64, Color("#FFFFFF"), 34.0, 0.26)
				spawn_burst(origin + d * 40.0, color, 9, 210.0, 3.2)
			else:
				# C: серия из трёх разрезающих серпов.
				var si2: int = 0
				while si2 < 3:
					var fa2: float = float(si2 - 1) * 0.35
					_spawn_crescent(origin + d * 10.0, ang + fa2, color if si2 != 1 else Color("#FFFFFF"), rr * (1.12 - float(si2) * 0.10), 1.5, 0.30 + float(si2) * 0.06, 0.0, 5.5)
					si2 += 1
				spawn_ring(origin, color, rr * 0.90, 0.36)
				spawn_burst(origin + d * 30.0, color, 10, 220.0, 3.4)
		"flame":
			if sl == 0:
				# Z: огненный шар.
				_spawn_shape(origin + d * 30.0, color, rr * 0.92, 0.34, 3, 0.0, ang)
				spawn_ring(origin + d * 30.0, color, rr * 0.80, 0.30)
				spawn_burst(origin + d * 38.0, color, 10, 250.0, 4.2)
				spawn_bolt(origin + d * 16.0, origin + d * rr * 1.55, Color("#FFD36E"), 0.26, 5.0)
				spawn_bolt(origin + d * 16.0 + perp * 10.0, origin + d * rr * 1.25 + perp * 18.0, Color("#FFB35C"), 0.24, 4.0)
			elif sl == 1:
				# X: пламенный рывок — огненный след из трёх конусов.
				var ftgt: Vector2 = origin + d * rr * 1.15
				var fk: int = 1
				while fk <= 3:
					_spawn_shape(origin.lerp(ftgt, float(fk) / 3.4), color, rr * (0.72 + float(fk) * 0.08), 0.32, 3, float(fk), ang)
					fk += 1
				spawn_ring(ftgt, color, rr * 0.86, 0.34)
				spawn_cross_spark(ftgt, Color("#FFD36E"), 28.0, 0.24)
				spawn_burst(ftgt, color, 12, 250.0, 4.0)
			else:
				# C: инферно — три столба пламени.
				_spawn_shape(origin, color, rr * 1.2, 0.52, 3, 0.0, ang)
				_spawn_shape(origin + d * 84.0 + perp * 54.0, color.lightened(0.12), rr * 0.86, 0.48, 3, 1.0, ang + 0.25)
				_spawn_shape(origin + d * 84.0 - perp * 54.0, color.lightened(0.05), rr * 0.86, 0.48, 3, -1.0, ang - 0.25)
				spawn_ring(origin, Color("#FFB35C"), rr * 1.28, 0.50)
				spawn_bolt(origin + d * 40.0 + Vector2(0.0, -rr), origin + d * 40.0, Color("#FFD36E"), 0.30, 5.0)
				spawn_burst(origin + d * 20.0, color, 14, 270.0, 4.2)
		"ice":
			if sl == 0:
				# Z: ледяное копьё.
				_spawn_shape(origin + d * 36.0, Color("#D8F6FF"), rr * 0.80, 0.34, 4, 0.0, ang)
				spawn_bolt(origin + d * 16.0, origin + d * rr * 1.7, color, 0.26, 4.0)
				spawn_ring(origin + d * 34.0, color, rr * 0.60, 0.28)
				spawn_burst(origin + d * 40.0, color, 8, 190.0, 3.2)
			elif sl == 1:
				# X: морозный взрыв — кристаллические кольца.
				spawn_ring(origin, color, rr * 0.98, 0.42)
				spawn_ring(origin, Color("#EAFBFF"), rr * 0.60, 0.32)
				_spawn_shape(origin, color, rr * 0.95, 0.42, 4, 0.0, ang)
				_spawn_shape(origin, Color("#FFFFFF"), rr * 0.62, 0.34, 4, 1.0, ang + 0.5)
				var ik: int = 0
				while ik < 5:
					var ia: float = ang + float(ik) * TAU / 5.0 + rng.randf_range(-0.18, 0.18)
					spawn_bolt(origin + Vector2(cos(ia), sin(ia)) * rr * 0.25, origin + Vector2(cos(ia), sin(ia)) * rr * 0.98, Color("#D8F6FF"), 0.28, 3.6)
					ik += 1
				spawn_burst(origin, color, 10, 200.0, 3.2)
			else:
				# C: ледяной мост — кристаллы цепочкой вперёд.
				var bk: int = 0
				while bk < 6:
					var bp: Vector2 = origin + d * (float(bk) * 36.0)
					_spawn_shape(bp, color if bk % 2 == 0 else Color("#FFFFFF"), rr * (0.42 + float(bk) * 0.035), 0.36 + float(bk) * 0.02, 4, float(bk), ang)
					if bk % 2 == 0:
						spawn_burst(bp, Color("#CFF5FF"), 4, 80.0, 3.0)
					bk += 1
				spawn_ring(origin, color, rr * 0.86, 0.36)
				spawn_bolt(origin + d * 30.0, origin + d * (rr + 190.0), Color("#EAFBFF"), 0.3, 4.0)
		"light":
			if sl == 0:
				# Z: световой луч.
				spawn_bolt(origin + d * 16.0, origin + d * rr * 2.3, color, 0.30, 7.0)
				_spawn_shape(origin + d * 30.0, color, rr * 0.90, 0.34, 5, 0.0, ang)
				_spawn_crescent(origin + d * 22.0, ang, Color("#FFF7CC"), rr * 1.05, 0.72, 0.26, 0.0, 5.5)
				spawn_ring(origin + d * 28.0, Color("#FFFBE2"), rr * 0.66, 0.28)
			elif sl == 1:
				# X: вспышка — сияющие кольца и лучи.
				spawn_ring(origin, Color("#FFE680"), rr * 1.12, 0.46)
				spawn_shockwave(origin, color, rr * 1.18, 0.42)
				_spawn_shape(origin, color, rr * 1.05, 0.42, 5, 1.0, ang)
				_spawn_shape(origin, Color("#FFFFFF"), rr * 0.66, 0.32, 5, 0.0, ang + 0.39)
				spawn_burst(origin, Color("#FFF2B8"), 14, 290.0, 3.6)
			else:
				# C: полёт — световые шевроны и лучи.
				_spawn_shape(origin, color, rr * 0.95, 0.42, 5, 0.0, ang)
				spawn_chevron_at(origin + d * 20.0, ang, color, rr * 0.70, 0.28, 0.0)
				spawn_chevron_at(origin + d * 54.0, ang, Color("#FFFFFF"), rr * 0.52, 0.24, 0.0)
				spawn_bolt(origin - d * 30.0, origin + d * 90.0, Color("#FFF7CC"), 0.24, 5.0)
				spawn_burst(origin, color, 10, 230.0, 3.4)
		"magma":
			if sl == 0:
				# Z: магмовый шар.
				_spawn_shape(origin + d * 30.0, color, rr * 0.86, 0.38, 6, 0.0, ang)
				spawn_bolt(origin + d * 26.0, origin + d * rr * 1.78, color, 0.30, 8.0)
				spawn_ring(origin + d * 34.0, Color("#FFD36E"), rr * 0.74, 0.32)
				spawn_burst(origin + d * 40.0, color, 12, 270.0, 4.4)
			elif sl == 1:
				# X: лавовая волна — широкий фронт магмы.
				var lk: int = 0
				while lk < 3:
					_spawn_shape(origin + d * (30.0 + float(lk) * 42.0), color if lk != 1 else Color("#FFB35C"), rr * (0.80 + float(lk) * 0.08), 0.40, 6, float(lk), ang)
					lk += 1
				_spawn_crescent(origin + d * 24.0, ang, color, rr * 1.06, 1.55, 0.34, 0.0, 6.0)
				spawn_ring(origin + d * 60.0, color, rr * 0.96, 0.36)
				spawn_burst(origin + d * 40.0, color, 14, 280.0, 4.4)
			else:
				# C: извержение — три кратера с лавовыми столбами.
				var ec2: Vector2 = origin + d * rr * 0.55
				var ek: int = -1
				while ek <= 1:
					var ep2: Vector2 = ec2 + d * (float(ek) * 78.0) + perp * (float(ek) * 46.0)
					_spawn_shape(ep2, color if ek == 0 else Color("#FFB35C"), rr * 0.74, 0.48, 6, float(ek), ang)
					_spawn_crater(ep2, color, rr * 0.58, 0.36, ang, 0.0)
					spawn_ring(ep2, Color("#FFD36E"), rr * 0.64, 0.34)
					ek += 1
				spawn_shockwave(ec2, color, rr * 1.28, 0.48)
				spawn_burst(ec2, color, 16, 300.0, 4.6)
		"thunder":
			if sl == 0:
				# Z: молния с неба.
				var tp: Vector2 = origin + d * rr * 0.72
				spawn_bolt(tp + Vector2(0.0, -rr * 1.35), tp, color, 0.30, 6.0)
				_spawn_shape(tp, color, rr * 0.74, 0.30, 7, 0.0, ang)
				spawn_ring(tp, color, rr * 0.60, 0.28)
				spawn_burst(tp, color, 10, 240.0, 3.4)
			elif sl == 1:
				# X: электрическая волна вокруг.
				spawn_ring(origin, color, rr * 1.05, 0.38)
				spawn_shockwave(origin, color.lightened(0.20), rr * 0.96, 0.40)
				_spawn_shape(origin, color, rr * 0.96, 0.38, 7, 1.0, ang)
				spawn_burst(origin, color, 12, 250.0, 3.4)
			else:
				# C: гроза — серия разрядов по площади.
				var sk: int = 0
				while sk < 4:
					var sa: float = ang + float(sk) * TAU / 4.0 + 0.35
					var sp2: Vector2 = origin + Vector2(cos(sa), sin(sa)) * rr * (0.55 + float(sk % 2) * 0.35)
					spawn_bolt(sp2 + Vector2(float(sk % 3 - 1) * 46.0, -rr * 1.5), sp2, color if sk % 2 == 0 else Color("#F4ECFF"), 0.28 + float(sk) * 0.04, 5.0)
					spawn_ring(sp2, color, rr * 0.48, 0.28)
					sk += 1
				_spawn_shape(origin, color, rr * 1.18, 0.52, 7, 2.0, ang)
				spawn_ring(origin, color.lightened(0.2), rr * 1.30, 0.46)
				spawn_burst(origin, color, 14, 290.0, 3.6)
		"portal":
			if sl == 0:
				# Z: портальный удар — овалы на входе и выходе.
				var pp: Vector2 = origin + d * rr * 1.15
				_spawn_shape(origin, color, rr * 0.80, 0.34, 8, 0.0, ang)
				_spawn_shape(pp, color.lightened(0.15), rr * 0.96, 0.38, 8, 1.0, ang)
				_spawn_crescent(pp, ang, Color("#F0E8FF"), rr * 0.90, 1.05, 0.28, 0.0, 5.5)
				spawn_bolt(origin, pp, Color("#C9B8FF"), 0.22, 5.0)
				spawn_burst(pp, color, 11, 230.0, 3.4)
			elif sl == 1:
				# X: пространственный сдвиг — два портала и призраки.
				var ps2: Vector2 = origin + d * rr * 1.8
				_spawn_shape(origin, color, rr * 0.86, 0.40, 8, 1.0, ang)
				_spawn_shape(ps2, color, rr * 0.92, 0.40, 8, 0.0, ang)
				spawn_ring(origin, color, rr * 0.72, 0.32)
				spawn_ring(ps2, color, rr * 0.86, 0.36)
				spawn_afterimage_pair(origin + d * 14.0, d, color.lightened(0.18), rr * 0.30)
				spawn_burst(ps2, color, 12, 210.0, 3.4)
			else:
				# C: телепорт — большой портал и пространственные кольца.
				_spawn_shape(origin, Color("#C9B8FF"), rr * 1.28, 0.56, 8, 1.0, ang)
				_spawn_shape(origin, Color("#F0E8FF"), rr * 0.82, 0.44, 8, 0.0, ang)
				spawn_ring(origin, color, rr * 1.10, 0.46)
				spawn_shockwave(origin, color, rr * 0.94, 0.42)
				spawn_afterimage_pair(origin + d * 12.0, d, color.lightened(0.18), rr * 0.30)
				spawn_spark(origin, Color("#F0E8FF"), 5.0, 0.42)
				spawn_burst(origin, color, 12, 230.0, 3.6)
		_:
			spawn_ring(origin, color, rr * 0.9, 0.34)
			spawn_burst(origin, color, 8, 200.0, 3.4)
	_in_fruit_vfx = prev_in
	if not prev_in and fruit_id != "":
		_play_sprite_layers(fruit_id, sl, origin + d * 24.0, d, rr * 1.5, color)


func spawn_combo_flash(pos: Vector2, color: Color = Color("#FFE680"), radius: float = 96.0) -> void:
	_wake()
	var idx: int = _alloc_slot(K_COMBO, pos, color, radius, 0.34)
	_ang[idx] = rng.randf_range(0.0, TAU)
	_aux[idx] = 6.0


func spawn_combo_text(pos: Vector2, count: int) -> void:
	_wake()
	if _n_life.size() != MAX_NUMBERS:
		_alloc_pools()
	var idx: int = _next_num
	_next_num = (_next_num + 1) % MAX_NUMBERS
	_n_pos[idx] = pos + Vector2(rng.randf_range(-8.0, 8.0), -10.0)
	_n_life[idx] = 0.95
	_n_lmax[idx] = 0.95
	_n_size[idx] = 30.0
	_n_vx[idx] = 0.0
	_n_col[idx] = Color("#FFE680")
	_n_text[idx] = "КОМБО x%d" % count
	_num_active = mini(_num_active + 1, MAX_NUMBERS)


func spawn_damage(pos: Vector2, amount: float, color: Color = Color.WHITE, crit: bool = false, skill: bool = false) -> void:
	_wake()
	if _n_life.size() != MAX_NUMBERS:
		_alloc_pools()
	var idx: int = _next_num
	_next_num = (_next_num + 1) % MAX_NUMBERS
	_n_pos[idx] = pos + Vector2(rng.randf_range(-12.0, 12.0), -18.0)
	_n_life[idx] = 0.82
	_n_lmax[idx] = 0.82
	var fsize: float = 25.0
	if crit:
		fsize = 34.0
	if skill:
		fsize = maxf(fsize, 31.0)
	_n_size[idx] = fsize
	_n_vx[idx] = rng.randf_range(-16.0, 16.0)
	_n_col[idx] = color
	_n_text[idx] = str(int(round(amount)))
	_num_active = mini(_num_active + 1, MAX_NUMBERS)

func _process(delta: float) -> void:
	time += delta
	if _series_timer > 0.0:
		_series_timer -= delta
		if _series_timer <= 0.0:
			_series_timer = 0.0
			_series_count = 0
	if game != null and is_instance_valid(game) and game.player != null:
		var cur_slot: String = game.player.active_kind()
		if cur_slot != _last_slot:
			if _last_slot != "":
				_cancel_sprites()
			_last_slot = cur_slot
	var any_spr: bool = false
	var si: int = 0
	while si < _sprites.size():
		if _spr_frames[si] <= 0:
			si += 1
			continue
		var sp: Sprite2D = _sprites[si]
		var sl: float = _spr_life[si] + delta
		_spr_life[si] = sl
		var lm: float = _spr_lmax[si]
		if sl >= lm:
			_spr_frames[si] = 0
			if is_instance_valid(sp):
				sp.visible = false
			si += 1
			continue
		any_spr = true
		var st: float = sl / lm
		var frames: Array = _spr_tex[si]
		if not frames.is_empty() and is_instance_valid(sp):
			var fi: int = clampi(int(st * float(frames.size())), 0, frames.size() - 1)
			sp.texture = frames[fi] as Texture2D
			var sc: float = _spr_scale[si] * (1.0 + st * 0.18)
			sp.scale = Vector2(sc, sc)
			var tc: Color = _spr_tint[si]
			tc.a = clampf((1.0 - st) * 1.6, 0.0, 1.0) * _spr_tint[si].a
			sp.modulate = tc
		si += 1
	var any_vfx: bool = false
	var i: int = 0
	while i < MAX_VFX:
		var k: int = _kind[i]
		if k == 0:
			i += 1
			continue
		if k == K_DASH_GHOST and _aux2[i] > 0.0:
			_aux2[i] = maxf(0.0, _aux2[i] - delta)
			any_vfx = true
			i += 1
			continue
		var life: float = _life[i] - delta
		_life[i] = life
		if life <= 0.0:
			_kind[i] = 0
			i += 1
			continue
		any_vfx = true
		if k == K_PARTICLE:
			var v: Vector2 = _vel[i].move_toward(Vector2.ZERO, 280.0 * delta)
			_vel[i] = v
			_pos[i] = _pos[i] + v * delta
		elif k == K_SPARK:
			var v2: Vector2 = _vel[i].move_toward(Vector2.ZERO, 40.0 * delta)
			_vel[i] = v2
			_pos[i] = _pos[i] + v2 * delta
		elif k == K_OBSIDIAN:
			_pos[i] = _pos[i] + Vector2(0.0, -12.0 * delta)
		elif k == K_DRAGON_DISC or k == K_DRAGON_METEOR:
			_pos[i] = _pos[i] + _vel[i] * delta
		elif k == K_DRAGON_STAR:
			var sv: Vector2 = _vel[i].move_toward(Vector2.ZERO, 190.0 * delta)
			_vel[i] = sv
			_pos[i] = _pos[i] + sv * delta
		i += 1
	var any_num: bool = false
	if _num_active > 0:
		var ni: int = 0
		while ni < MAX_NUMBERS:
			var nl: float = _n_life[ni]
			if nl > 0.0:
				nl -= delta
				_n_life[ni] = nl
				if nl > 0.0:
					any_num = true
					_n_pos[ni] = _n_pos[ni] + Vector2(_n_vx[ni] * delta, -52.0 * delta)
			ni += 1
		if not any_num:
			_num_active = 0
	var has_proj: bool = game != null and is_instance_valid(game) and not game.projectiles.is_empty()
	var active: bool = any_vfx or any_num or has_proj or any_spr
	if active:
		_redraw_accum += delta
		if _redraw_accum >= VFX_REDRAW_INTERVAL:
			_redraw_accum = 0.0
			queue_redraw()
	elif was_active:
		_redraw_accum = 0.0
		queue_redraw()
	was_active = active
	if not active:
		set_process(false)
		visible = false

func _draw() -> void:
	if _kind.size() == MAX_VFX:
		if game != null and is_instance_valid(game):
			var pi2: int = 0
			var pcount: int = game.projectiles.size()
			while pi2 < pcount:
				var proj: Dictionary = game.projectiles[pi2]
				var ppos: Vector2 = proj["pos"] as Vector2
				var pcol: Color = proj["color"] as Color
				var prad: float = float(proj.get("radius", 18.0))
				draw_circle(ppos, prad * 1.9, Color(pcol.r, pcol.g, pcol.b, 0.24))
				draw_circle(ppos, prad, pcol)
				draw_circle(ppos + Vector2(-prad * 0.25, -prad * 0.25), prad * 0.38, pcol.lightened(0.45))
				pi2 += 1
		var i: int = 0
		while i < MAX_VFX:
			var k: int = _kind[i]
			if k == 0:
				i += 1
				continue
			if k == K_DASH_GHOST and _aux2[i] > 0.0:
				i += 1
				continue
			var t: float = 1.0 - _life[i] / _lmax[i]
			var col: Color = _col[i]
			var pos: Vector2 = _pos[i]
			var rad: float = _rad[i]
			if k == K_PARTICLE:
				col.a = clampf(_life[i] / _lmax[i], 0.0, 1.0)
				draw_circle(pos, rad * (0.4 + col.a * 0.6), col)
			elif k == K_SPARK:
				col.a = (1.0 - t) * 0.9
				var tw: float = 0.7 + 0.3 * sin(time * 16.0 + _seed[i])
				draw_circle(pos, rad * (1.0 - t * 0.5) * tw, col)
				draw_circle(pos, rad * 2.1 * tw, Color(col.r, col.g, col.b, col.a * 0.22))
			elif k == K_RING:
				col.a = (1.0 - t) * 0.9
				var r: float = rad * (0.25 + 0.75 * t)
				draw_arc(pos, r, 0.0, TAU, 12, col, _aux[i] * (1.0 - t * 0.6), false)
			elif k == K_SHOCKWAVE:
				col.a = (1.0 - t) * 0.72
				var sr: float = rad * (0.18 + 0.82 * t)
				draw_arc(pos, sr, 0.0, TAU, 12, col, _aux[i] * (1.0 - t * 0.75), false)
				var inner: float = sr * 0.72
				draw_arc(pos, inner, 0.0, TAU, 12, Color(col.r, col.g, col.b, col.a * 0.6), _aux[i] * 0.5 * (1.0 - t * 0.7), false)
				draw_circle(pos, rad * 0.16 * (1.0 - t), Color(1.0, 1.0, 1.0, (1.0 - t) * 0.35))
			elif k == K_SLASH:
				_draw_crescent_shape(pos, _ang[i], rad, _arc[i], _aux[i], col, 1.0 - t, t)
			elif k == K_BOLT:
				col.a = 1.0 - t * 0.65
				var from: Vector2 = pos
				var to: Vector2 = _pos2[i]
				var s: float = _seed[i]
				_bolt_pts[0] = from
				var q: int = 1
				while q <= 5:
					var f: float = float(q) / 5.0
					var bp: Vector2 = from.lerp(to, f)
					if q < 5:
						bp += Vector2(sin(s + float(q) * 2.3), cos(s * 1.7 + float(q) * 1.9)) * 14.0
					_bolt_pts[q] = bp
					q += 1
				draw_polyline(_bolt_pts, col, rad * (1.0 - t * 0.4), false)
				draw_polyline(_bolt_pts, Color(1.0, 1.0, 1.0, col.a * 0.75), maxf(1.6, rad * 0.4), false)
				draw_circle(to, 13.0 * (1.0 - t * 0.4), col)
			elif k == K_OBSIDIAN:
				var oa: float = clampf(_life[i] / _lmax[i], 0.0, 1.0)
				draw_circle(pos, rad * (0.6 + 0.5 * t), Color(0.07, 0.05, 0.12, oa * 0.62))
				draw_circle(pos + Vector2(_aux[i] * 14.0, 3.0), rad * (0.42 + 0.35 * t), Color(0.02, 0.02, 0.05, oa * 0.55))
				draw_circle(pos + Vector2(-_aux[i] * 8.0, -6.0), rad * 0.34, Color(0.32, 0.20, 0.52, oa * 0.45))
			elif k == K_INSTINCT:
				col.a = (1.0 - t) * 0.9
				var ir: float = rad * (0.55 + 0.55 * t)
				draw_arc(pos, ir, time * 4.0, time * 4.0 + TAU * 0.82, 12, col, _aux[i] * (1.0 - t * 0.5), false)
				draw_arc(pos, ir * 0.74, -time * 5.0, -time * 5.0 + TAU * 0.64, 12, Color(1.0, 1.0, 1.0, col.a * 0.8), 2.4, false)
			elif k == K_AFTERIMAGE:
				col.a = clampf(_life[i] / _lmax[i], 0.0, 1.0) * 0.42
				var fdir: Vector2 = _pos2[i]
				var lean: float = fdir.x * 4.0
				var sx: float = -fdir.x * 5.0
				draw_circle(pos + Vector2(lean, 4.0), rad * 0.92, col)
				draw_circle(pos + Vector2(lean + sx, -10.0), rad * 0.78, col)
				draw_circle(pos + Vector2(lean + sx, 16.0), rad * 0.74, col)
				draw_circle(pos + Vector2(lean + sx, -28.0), rad * 0.58, col)
				draw_line(pos + Vector2(lean + sx - rad * 0.7, -4.0), pos + Vector2(lean + sx + rad * 0.7, 6.0), Color(1.0, 1.0, 1.0, col.a * 1.8), 4.0, false)
			elif k == K_FRUIT_RING:
				col.a = (1.0 - t) * 0.85
				var fr: float = rad * (0.4 + 0.6 * t)
				draw_arc(pos, fr, _ang[i] + time * 3.0, _ang[i] + time * 3.0 + PI * 1.4, 12, col, 5.0 * (1.0 - t * 0.5), false)
				draw_arc(pos, fr * 0.7, -time * 4.0, -time * 4.0 + PI * 1.1, 12, Color(1.0, 1.0, 1.0, col.a * 0.7), 2.5, false)
			elif k == K_COMBO:
				col.a = clampf((1.0 - t) * 1.15, 0.0, 1.0)
				var cr: float = rad * (0.35 + 0.65 * t)
				var rot: float = _ang[i] + t * 1.4
				draw_circle(pos, cr * 0.24 * (1.0 - t), Color(1.0, 1.0, 1.0, col.a * 0.55))
				draw_arc(pos, cr, rot, rot + TAU, 12, col, 4.5 * (1.0 - t * 0.55), false)
				draw_arc(pos, cr * 0.62, -rot, -rot + TAU, 12, Color(col.r, col.g, col.b, col.a * 0.7), 2.4, false)
				var dx: Vector2 = Vector2(cos(rot), sin(rot)) * cr * 0.88
				var dy: Vector2 = Vector2(-dx.y, dx.x)
				draw_line(pos - dx, pos + dx, Color(1.0, 1.0, 0.92, col.a * 0.9), 3.0, false)
				draw_line(pos - dy, pos + dy, Color(col.r, col.g, col.b, col.a * 0.85), 2.6, false)
			elif k == K_CHEVRON:
				_draw_chevron_shape(pos, _ang[i], rad, col, 1.0 - t, t, _style[i])
			elif k == K_WIND_CONE:
				_draw_wind_cone(pos, _ang[i], rad, col, 1.0 - t, t)
			elif k == K_RIBBON:
				_draw_ribbon_shape(pos, _ang[i], rad, col, 1.0 - t, t)
			elif k == K_DASH_GHOST:
				_draw_dash_ghost(pos, _pos2[i], rad, col, clampf(_life[i] / _lmax[i], 0.0, 1.0))
			elif k == K_PRESSURE:
				_draw_pressure_shape(pos, _ang[i], rad, col, 1.0 - t, t, _style[i])
			elif k == K_MELEE_RING:
				_draw_melee_ring_shape(pos, rad, col, 1.0 - t, t, _style[i])
			elif k == K_CRATER:
				_draw_crater_shape(pos, rad, col, 1.0 - t, t, _ang[i], _aux[i])
			elif k == K_CROSS_SPARK:
				_draw_cross_spark_shape(pos, rad, col, 1.0 - t, t, _ang[i])
			elif k == K_FRUIT_SHAPE:
				_draw_fruit_shape(pos, rad, col, 1.0 - t, t, int(round(_style[i])), _aux2[i], _ang[i])
			elif k == K_DRAGON_JET:
				var ajet: float = clampf(_life[i] / _lmax[i] * 1.7, 0.0, 1.0)
				_draw_dragon_flame_cone(pos, _pos2[i], rad, ajet, t, _seed[i])
			elif k == K_DRAGON_BEAM:
				var to_b: Vector2 = _pos2[i]
				var diff_b: Vector2 = to_b - pos
				var len_b: float = diff_b.length()
				if len_b > 1.0:
					var db: Vector2 = diff_b / len_b
					var perpb: Vector2 = Vector2(-db.y, db.x)
					var ab: float = clampf(_life[i] / _lmax[i] * 2.0, 0.0, 1.0)
					var wb: float = rad * (0.80 + 0.20 * ab)
					draw_line(pos, to_b, Color(0.165, 0.043, 0.047, ab * 0.62), wb * 2.45, false)
					draw_line(pos, to_b, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, ab * 0.95), wb * 1.80, false)
					draw_line(pos, to_b, Color(DR_HI.r, DR_HI.g, DR_HI.b, ab * 0.95), wb * 1.12, false)
					draw_line(pos, to_b, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ab * 0.96), wb * 0.54, false)
					draw_line(pos, to_b, Color(1.0, 1.0, 0.92, ab * 0.80), wb * 0.20, false)
					draw_circle(to_b, wb * 1.55, Color(DR_HI.r, DR_HI.g, DR_HI.b, ab * 0.42))
					draw_circle(to_b, wb * 0.76, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ab * 0.88))
					draw_circle(pos, wb * 1.95, Color(DR_HI.r, DR_HI.g, DR_HI.b, ab * 0.34))
					draw_circle(pos, wb * 0.92, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ab * 0.90))
					draw_line(pos - perpb * wb * 2.5, pos + perpb * wb * 2.5, Color(0.165, 0.043, 0.047, ab * 0.72), wb * 0.95, false)
					draw_line(pos - perpb * wb * 2.3, pos + perpb * wb * 2.3, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ab * 0.92), wb * 0.44, false)
			elif k == K_DRAGON_RING:
				var ar: float = clampf(_life[i] / _lmax[i] * 1.25, 0.0, 1.0)
				var rxr: float = rad * (0.62 + 0.62 * t)
				var ryr: float = rxr * 0.36
				var angp: float = _ang[i] + PI * 0.5
				var car: float = cos(angp)
				var sar: float = sin(angp)
				var qr: int = 0
				while qr < 17:
					var aar: float = TAU * float(qr % 16) / 16.0 + time * 1.4
					var lxr: float = cos(aar) * rxr
					var lyr: float = sin(aar) * ryr
					_dr_ov[qr] = pos + Vector2(lxr * car - lyr * sar, lxr * sar + lyr * car)
					qr += 1
				draw_polyline(_dr_ov, Color(0.165, 0.043, 0.047, ar * 0.86), 11.5 * (1.0 - t * 0.30), false)
				draw_polyline(_dr_ov, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, ar * 0.94), 7.4 * (1.0 - t * 0.30), false)
				draw_polyline(_dr_ov, Color(DR_HI.r, DR_HI.g, DR_HI.b, ar * 0.95), 4.2 * (1.0 - t * 0.30), false)
				draw_polyline(_dr_ov, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ar * 0.96), 2.0 * (1.0 - t * 0.25), false)
			elif k == K_DRAGON_TETHER:
				var at: float = clampf(_life[i] / _lmax[i] * 1.25, 0.0, 1.0)
				var dt: Vector2 = _pos2[i] - pos
				var lt: float = dt.length()
				if lt > 1.0:
					var ndt: Vector2 = dt / lt
					var pt: Vector2 = Vector2(-ndt.y, ndt.x)
					var ampt: float = (16.0 + rad * 0.45) * minf(1.0, lt / 150.0 + 0.30)
					var strand: int = 0
					while strand < 3:
						var phase_t: float = float(strand) * TAU / 3.0 + time * 7.5
						var qt: int = 0
						while qt <= 14:
							var ft: float = float(qt) / 14.0
							var envt: float = sin(ft * PI)
							var wavet: float = sin(ft * PI * 3.2 - time * 8.0 + phase_t) * ampt * envt
							_dr_pts[qt] = pos + ndt * (lt * ft) + pt * wavet
							qt += 1
						_dr_pts[15] = _dr_pts[14]
						draw_polyline(_dr_pts, Color(0.165, 0.043, 0.047, at * 0.72), rad + 5.5, false)
						draw_polyline(_dr_pts, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, at * 0.92), rad + 2.8, false)
						draw_polyline(_dr_pts, Color(DR_HI.r, DR_HI.g, DR_HI.b, at * 0.95), maxf(1.6, rad * 0.60), false)
						strand += 1
					var pulse_t: float = 0.7 + 0.3 * sin(time * 10.0)
					draw_circle(_pos2[i], 12.0 * pulse_t, Color(0.165, 0.043, 0.047, at * 0.72))
					draw_circle(_pos2[i], 8.5 * pulse_t, Color(DR_HI.r, DR_HI.g, DR_HI.b, at * 0.88))
					draw_circle(_pos2[i], 4.0 * pulse_t, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, at * 0.95))
					draw_arc(_pos2[i], 19.0 + 4.0 * sin(time * 9.0), 0.0, TAU, 12, Color(DR_HI.r, DR_HI.g, DR_HI.b, at * 0.75), 2.6, false)
			elif k == K_DRAGON_DISC:
				var ad: float = clampf(_life[i] / _lmax[i] * 1.4, 0.0, 1.0)
				var tilt: float = _ang[i] + sin(time * 6.0) * 0.16
				var ctd: float = cos(tilt)
				var std: float = sin(tilt)
				var layd: int = 0
				while layd < 3:
					var rrd: float = rad * (1.10 if layd == 0 else (0.86 if layd == 1 else 0.48))
					var ryd: float = rrd * 0.42
					var qd: int = 0
					while qd < 16:
						var aad: float = TAU * float(qd) / 16.0 + (time * 3.4 if layd == 2 else time * 1.2)
						var lxd: float = cos(aad) * rrd
						var lyd: float = sin(aad) * ryd
						_dr_fill[qd] = pos + Vector2(lxd * ctd - lyd * std, lxd * std + lyd * ctd)
						qd += 1
					if layd == 0:
						draw_colored_polygon(_dr_fill, Color(0.165, 0.043, 0.047, ad * 0.90))
					elif layd == 1:
						draw_colored_polygon(_dr_fill, Color(col.r, col.g * 0.78, col.b * 0.62, ad * 0.94))
					else:
						draw_colored_polygon(_dr_fill, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ad * 0.96))
					layd += 1
				draw_arc(pos, rad * (0.95 + 0.18 * sin(time * 10.0)), time * 2.4, time * 2.4 + PI * 1.25, 12, Color(DR_HI.r, DR_HI.g, DR_HI.b, ad * 0.80), 3.0, false)
				draw_arc(pos, rad * 0.66, -time * 3.1, -time * 3.1 + PI * 1.05, 12, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ad * 0.78), 2.2, false)
			elif k == K_DRAGON_METEOR:
				var am: float = clampf(_life[i] / _lmax[i] * 1.5, 0.0, 1.0)
				var dirm: Vector2 = _vel[i].normalized()
				if dirm.length() < 0.5:
					dirm = Vector2(0.707, 0.707)
				var perpm: Vector2 = Vector2(-dirm.y, dirm.x)
				var tailm: float = rad * 4.6 * (0.55 + 0.45 * am)
				var tail_pt: Vector2 = pos - dirm * tailm
				draw_line(tail_pt, pos, Color(0.165, 0.043, 0.047, am * 0.60), rad * 1.62, false)
				draw_line(tail_pt, pos, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, am * 0.90), rad * 1.14, false)
				draw_line(tail_pt + dirm * tailm * 0.25, pos, Color(DR_HI.r, DR_HI.g, DR_HI.b, am * 0.94), rad * 0.70, false)
				draw_line(tail_pt + dirm * tailm * 0.55, pos, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, am * 0.95), rad * 0.34, false)
				var ti_m: int = 0
				while ti_m < 2:
					var sgn_m: float = 1.0 if ti_m == 0 else -1.0
					_tri_pts[0] = pos - dirm * rad * 0.2 + perpm * (sgn_m * rad * 0.35)
					_tri_pts[1] = pos - dirm * rad * (1.85 + 0.5 * float(ti_m)) + perpm * (sgn_m * rad * 1.15)
					_tri_pts[2] = pos - dirm * rad * 0.2 - perpm * (sgn_m * rad * 0.2)
					draw_colored_polygon(_tri_pts, Color(DR_HI.r, DR_HI.g, DR_HI.b, am * 0.72))
					ti_m += 1
				draw_circle(pos, rad * 1.24, Color(0.165, 0.043, 0.047, am * 0.90))
				draw_circle(pos, rad, Color(DR_BODY.r, DR_BODY.g, DR_BODY.b, am * 0.96))
				draw_circle(pos, rad * 0.58, Color(DR_HI.r, DR_HI.g, DR_HI.b, am * 0.96))
				draw_circle(pos, rad * 0.28, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, am * 0.98))
			elif k == K_DRAGON_LIGHTNING:
				_draw_dragon_lightning_shape(pos, _aux[i], rad, col, 1.0 - t, t, _seed[i])
			elif k == K_DRAGON_CLAW:
				var ac: float = clampf((1.0 - t) * 1.30, 0.0, 1.0)
				var sv: int = int(round(_style[i]))
				var hybrid_c: bool = sv >= 5
				var idx_c: int = (sv - 5) if hybrid_c else sv
				var total_c: int = 5 if hybrid_c else 4
				var is_final_c: bool = idx_c >= total_c - 1
				var ang0: float = _ang[i]
				var fwd_c: Vector2 = Vector2(cos(ang0), sin(ang0))
				var side_v: Vector2 = Vector2(-sin(ang0), cos(ang0))
				var thick_c: float = rad * (0.094 if hybrid_c else 0.082)
				if idx_c <= 0:
					# 1-й удар: два длинных косых когтя крест-накрест.
					_draw_dragon_claw_mark(pos + side_v * (rad * 0.05), ang0 + 0.16, rad * 1.00, 1.06, thick_c, ac, t, col)
					_draw_dragon_claw_mark(pos - side_v * (rad * 0.11) + fwd_c * (rad * 0.03), ang0 - 0.12, rad * 0.88, 0.98, thick_c * 0.88, ac, t, col)
				elif idx_c == 1:
					# 2-й удар: перекрестный веер из трёх разрезов.
					_draw_dragon_claw_mark(pos, ang0 + 0.44, rad * 0.94, 1.00, thick_c, ac, t, col)
					_draw_dragon_claw_mark(pos, ang0 - 0.38, rad * 0.98, 1.02, thick_c, ac, t, col)
					_draw_dragon_claw_mark(pos + fwd_c * (rad * 0.08), ang0 + 0.02, rad * 0.78, 0.86, thick_c * 0.84, ac, t, col)
				elif idx_c == 2:
					# 3-й удар: широкий веер из 4 (гибрид — 5) параллельных когтей.
					var cnt_c: int = 5 if hybrid_c else 4
					var ci: int = 0
					while ci < cnt_c:
						var cf: float = float(ci) - float(cnt_c - 1) * 0.5
						_draw_dragon_claw_mark(pos + side_v * (cf * rad * 0.13) - fwd_c * (absf(cf) * rad * 0.04), ang0 + cf * 0.15, rad * (0.88 + 0.05 * absf(cf)), 0.96, thick_c * 0.88, ac, t, col)
						ci += 1
				else:
					# Финальный удар: огромный крестовой разрез (X) с росчерком в центре.
					_draw_dragon_claw_mark(pos, ang0 + 0.68, rad * 1.06, 1.20, thick_c * 1.28, ac, t, col)
					_draw_dragon_claw_mark(pos, ang0 - 0.68, rad * 1.06, 1.20, thick_c * 1.28, ac, t, col)
					_draw_dragon_claw_mark(pos + fwd_c * (rad * 0.10), ang0, rad * 0.74, 0.82, thick_c * 0.84, ac * 0.9, t, col)
				if is_final_c:
					draw_arc(pos, rad * (0.54 + 0.26 * t), ang0 - 1.0, ang0 + 1.0, 12, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ac * 0.78), 3.2, false)
			elif k == K_DRAGON_SLASH:
				var asl: float = clampf((1.0 - t) * 1.24, 0.0, 1.0)
				_draw_dragon_crescent(pos, _ang[i], rad, 1.12, _aux[i], asl, t, col)
				draw_arc(pos, rad * (0.66 + 0.30 * t), _ang[i] - 0.55, _ang[i] + 0.55, 10, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, asl * 0.78), 2.4, false)
			elif k == K_DRAGON_STAR:
				var ast: float = clampf(_life[i] / _lmax[i], 0.0, 1.0)
				var rr_s: float = rad * (0.55 + 0.75 * ast)
				var rot_s: float = _ang[i] + time * 3.2
				var cas: float = cos(rot_s)
				var sas: float = sin(rot_s)
				var lays: int = 0
				while lays < 3:
					var rmul: float = 1.45 if lays == 0 else (1.0 if lays == 1 else 0.50)
					var r0: float = rr_s * rmul
					var r_in_s: float = r0 * 0.30
					var r1: float = r0 * 0.72
					var r_in_h: float = r1 * 0.26
					# Вертикальная ось звезды.
					_quad_pts[0] = pos + Vector2(0.0, -r0 * 1.35)
					_quad_pts[1] = pos + Vector2(r_in_s, 0.0)
					_quad_pts[2] = pos + Vector2(0.0, r0 * 0.65)
					_quad_pts[3] = pos + Vector2(-r_in_s, 0.0)
					var qs: int = 0
					while qs < 4:
						var pq: Vector2 = _quad_pts[qs] - pos
						_quad_pts[qs] = pos + Vector2(pq.x * cas - pq.y * sas, pq.x * sas + pq.y * cas)
						qs += 1
					if lays == 0:
						draw_colored_polygon(_quad_pts, Color(0.165, 0.043, 0.047, ast * 0.86))
					elif lays == 1:
						draw_colored_polygon(_quad_pts, Color(DR_HI.r, DR_HI.g, DR_HI.b, ast * 0.94))
					else:
						draw_colored_polygon(_quad_pts, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, ast * 0.96))
					# Горизонтальная ось звезды.
					_quad_pts[0] = pos + Vector2(r1 * 1.25, 0.0)
					_quad_pts[1] = pos + Vector2(0.0, r_in_h)
					_quad_pts[2] = pos + Vector2(-r1 * 1.25, 0.0)
					_quad_pts[3] = pos + Vector2(0.0, -r_in_h)
					qs = 0
					while qs < 4:
						var pq2: Vector2 = _quad_pts[qs] - pos
						_quad_pts[qs] = pos + Vector2(pq2.x * cas - pq2.y * sas, pq2.x * sas + pq2.y * cas)
						qs += 1
					if lays == 0:
						draw_colored_polygon(_quad_pts, Color(0.165, 0.043, 0.047, ast * 0.82))
					elif lays == 1:
						draw_colored_polygon(_quad_pts, Color(DR_HI.r, DR_HI.g, DR_HI.b, ast * 0.92))
					else:
						draw_colored_polygon(_quad_pts, Color(1.0, 0.96, 0.68, ast * 0.96))
					lays += 1
				draw_circle(pos, rr_s * 0.20, Color(1.0, 0.98, 0.82, ast * 0.92))
			elif k == K_DRAGON_PORTAL:
				_draw_dragon_portal(pos, rad, 1.0 - t, t, _ang[i])
			elif k == K_DRAGON_WINGS:
				_draw_dragon_wings(pos, _ang[i], rad, 1.0 - t, t)
			elif k == K_DRAGON_VORTEX:
				var avx: float = clampf(_life[i] / _lmax[i] * 1.30, 0.0, 1.0)
				_draw_dragon_vortex(pos, rad, col, avx, t, _seed[i], _style[i])
			elif k == K_DRAGON_PILLAR:
				var apl: float = clampf(_life[i] / _lmax[i] * 1.45, 0.0, 1.0)
				_draw_dragon_pillar(pos, rad, _aux[i], col, apl, t, _seed[i])
			elif k == K_DRAGON_PURPLE_BURST:
				var apb: float = clampf(_life[i] / _lmax[i] * 1.20, 0.0, 1.0)
				_draw_dragon_purple_burst(pos, rad, apb, t, _seed[i])
			i += 1
	if _num_active > 0:
		var fnt: Font = _font if _font != null else ThemeDB.fallback_font
		var ni2: int = 0
		while ni2 < MAX_NUMBERS:
			var nl: float = _n_life[ni2]
			if nl > 0.0:
				var t4: float = 1.0 - nl / _n_lmax[ni2]
				var col4: Color = _n_col[ni2]
				var pop: float = 1.0 + 0.28 * maxf(0.0, 1.0 - t4 * 5.0)
				col4.a = clampf(1.0 - t4 * 0.85, 0.0, 1.0)
				var fsize: int = int(_n_size[ni2] * pop)
				var ppos2: Vector2 = _n_pos[ni2]
				var out_col: Color = Color(0.03, 0.10, 0.17, col4.a * 0.65)
				draw_string(fnt, ppos2 + Vector2(-44.0, 0.0), _n_text[ni2], HORIZONTAL_ALIGNMENT_CENTER, 88.0, fsize, out_col)
				draw_string(fnt, ppos2 + Vector2(-44.0, -1.5), _n_text[ni2], HORIZONTAL_ALIGNMENT_CENTER, 88.0, fsize, col4)
			ni2 += 1

## Длинный тонкий сужающийся серп в два слоя: цветная аура + белое лезвие.
## Один проход тригонометрии на оба слоя: 11 углов вместо 44, буферы переиспользуются.
func _draw_crescent_shape(pos: Vector2, ang: float, rad: float, arc: float, thick: float, col: Color, alpha: float, t: float) -> void:
	var base_r: float = rad * (0.80 + 0.26 * t)
	var blade_w: float = thick * (1.0 - t * 0.35)
	var a: float = clampf(alpha, 0.0, 1.0)
	var n: int = CRESCENT_SEG
	var start: float = ang - arc * 0.5
	var extra: float = blade_w * 2.2
	var k: int = 0
	while k <= n:
		var th: float = start + arc * (float(k) / float(n))
		var cs: float = cos(th)
		var sn: float = sin(th)
		var tp: float = _taper[k]
		var r_aura: float = base_r + extra * tp
		var r_in: float = base_r - blade_w * tp
		var ii: int = n + 1 + (n - k)
		_poly_big[k] = pos + Vector2(cs * r_aura, sn * r_aura)
		_poly_big[ii] = pos + Vector2(cs * r_in, sn * r_in)
		_poly_big2[k] = pos + Vector2(cs * base_r, sn * base_r)
		_poly_big2[ii] = pos + Vector2(cs * r_in, sn * r_in)
		k += 1
	draw_colored_polygon(_poly_big, Color(col.r, col.g, col.b, a * 0.55))
	draw_colored_polygon(_poly_big2, Color(1.0, 1.0, 1.0, a * 0.94))


## Два вложенных V-шеврона с белой кромкой (рывок/ветряные порывы).
func _draw_chevron_shape(pos: Vector2, ang: float, rad: float, col: Color, alpha: float, t: float, _style_v: float) -> void:
	var dv: Vector2 = Vector2(cos(ang), sin(ang))
	var pv: Vector2 = Vector2(-dv.y, dv.x)
	var a: float = clampf(alpha, 0.0, 1.0)
	var aura: Color = Color(col.r, col.g, col.b, a * 0.55)
	var white: Color = Color(1.0, 1.0, 1.0, a * 0.92)
	var layer: int = 0
	while layer < 2:
		var sv: float = rad * (1.0 if layer == 0 else 0.66)
		var apex: Vector2 = pos + dv * (sv * (0.55 - t * 0.28))
		var arm: float = sv * (0.72 - t * 0.18)
		var half: float = sv * 0.50
		var l: Vector2 = apex - dv * arm + pv * half
		var r: Vector2 = apex - dv * arm - pv * half
		_chev_pts[0] = l
		_chev_pts[1] = apex
		_chev_pts[2] = r
		draw_polyline(_chev_pts, aura, 13.0, false)
		draw_polyline(_chev_pts, white, 4.0, false)
		layer += 1


## Конус сжатого воздуха рывка с линиями потока.
func _draw_wind_cone(pos: Vector2, ang: float, rad: float, col: Color, alpha: float, t: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	var length: float = rad * (0.78 + 0.34 * t)
	var half: float = 0.42
	var apex: Vector2 = pos - Vector2(cos(ang), sin(ang)) * (rad * 0.28)
	_fan_pts[0] = apex
	var k: int = 1
	while k <= 5:
		var f: float = float(k - 1) / 4.0
		var th: float = ang - half + half * 2.0 * f
		_fan_pts[k] = apex + Vector2(cos(th), sin(th)) * length
		k += 1
	draw_colored_polygon(_fan_pts, Color(col.r, col.g, col.b, a * 0.20))
	var l: int = 0
	while l < 4:
		var th2: float = ang + (float(l) - 1.5) * 0.17
		var dv: Vector2 = Vector2(cos(th2), sin(th2))
		var p1: Vector2 = apex + dv * length * (0.16 + 0.08 * float(l % 2))
		var p2: Vector2 = apex + dv * length * (0.82 - 0.06 * float(l % 2))
		draw_line(p1, p2, Color(1.0, 1.0, 1.0, a * 0.42), 2.6, false)
		l += 1
	draw_arc(apex, length, ang - half, ang + half, 12, Color(1.0, 1.0, 1.0, a * 0.72), 3.0, false)


## Лента ветра: три изогнутые струи с белой сердцевиной.
func _draw_ribbon_shape(pos: Vector2, ang: float, rad: float, col: Color, alpha: float, t: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	var dv: Vector2 = Vector2(cos(ang), sin(ang))
	var pv: Vector2 = Vector2(-dv.y, dv.x)
	var r: int = 0
	while r < 3:
		var off: float = (float(r) - 1.0) * rad * 0.16
		var len_r: float = rad * (0.9 + 0.3 * t) * (1.0 - absf(float(r) - 1.0) * 0.18)
		var k: int = 0
		while k < 9:
			var f: float = float(k) / 8.0
			var wave: float = sin(f * PI * 1.6 + float(r) * 1.7 + t * 3.0) * (8.0 + float(r) * 3.0)
			_ribbon_pts[k] = pos - dv * (f * len_r) + pv * (off + wave * (1.0 - f * 0.4))
			k += 1
		draw_polyline(_ribbon_pts, Color(col.r, col.g, col.b, a * 0.45), 7.0, false)
		draw_polyline(_ribbon_pts, Color(1.0, 1.0, 1.0, a * 0.78), 2.4, false)
		r += 1


## Гаснущий призрак рывка (силуэт чубрика).
func _draw_dash_ghost(pos: Vector2, fdir: Vector2, rad: float, col: Color, alpha: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0) * 0.50
	var body: Color = Color(col.r, col.g, col.b, a)
	draw_circle(pos + Vector2(0.0, 4.0), rad * 0.94, body)
	draw_circle(pos + Vector2(fdir.x * 4.0, -11.0), rad * 0.80, body)
	draw_circle(pos + Vector2(fdir.x * 5.0 - 5.0, -14.0), rad * 0.20, Color(1.0, 1.0, 1.0, a * 1.6))
	draw_circle(pos + Vector2(fdir.x * 5.0 + 5.0, -14.0), rad * 0.20, Color(1.0, 1.0, 1.0, a * 1.6))
	draw_line(pos - fdir * rad * 0.9 + Vector2(0.0, -6.0), pos - fdir * rad * 0.1 + Vector2(0.0, -6.0), Color(1.0, 1.0, 1.0, a * 1.2), 3.0, false)


## Полусфера давления у кулака (борьба).
func _draw_pressure_shape(pos: Vector2, ang: float, rad: float, col: Color, alpha: float, t: float, style_v: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	var r: float = rad * (0.48 + 0.80 * t)
	var half: float = 1.32
	_half_pts[0] = pos
	var k: int = 1
	while k <= 8:
		var f: float = float(k - 1) / 7.0
		var th: float = ang - half + half * 2.0 * f
		_half_pts[k] = pos + Vector2(cos(th), sin(th)) * r
		k += 1
	var fill_a: float = a * (0.34 if style_v < 0.5 else 0.52)
	draw_colored_polygon(_half_pts, Color(col.r, col.g, col.b, fill_a))
	draw_arc(pos, r, ang - half, ang + half, 10, Color(1.0, 1.0, 1.0, a * 0.86), 3.2, false)
	draw_arc(pos, r * 0.64, ang - half * 0.82, ang + half * 0.82, 8, Color(col.r, col.g, col.b, a * 0.7), 2.0, false)


## Концентрические кольца в точке попадания (борьба).
func _draw_melee_ring_shape(pos: Vector2, rad: float, col: Color, alpha: float, t: float, style_v: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	var r: float = rad * (0.34 + 0.88 * t)
	if style_v < 0.5:
		draw_arc(pos, r, 0.0, TAU, 12, Color(col.r, col.g, col.b, a * 0.90), 5.0 * (1.0 - t * 0.55), false)
		draw_arc(pos, r * 0.72, 0.0, TAU, 12, Color(col.r, col.g, col.b, a * 0.55), 2.4 * (1.0 - t * 0.5), false)
	elif style_v < 1.5:
		draw_arc(pos, r * 0.86, 0.0, TAU, 12, Color(col.r, col.g, col.b, a * 0.78), 3.4 * (1.0 - t * 0.5), false)
	else:
		draw_arc(pos, r * 0.62, 0.0, TAU, 12, Color(1.0, 1.0, 1.0, a * 0.88), 2.8 * (1.0 - t * 0.5), false)


## Двойной кратер давления (3-й удар борьбы / тяжёлые удары).
func _draw_crater_shape(pos: Vector2, rad: float, col: Color, alpha: float, t: float, ang: float, variant: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	var r: float = rad * (0.38 + 0.92 * t)
	draw_circle(pos, r * 0.42, Color(0.02, 0.03, 0.05, a * 0.22))
	draw_arc(pos, r, 0.0, TAU, 12, Color(col.r, col.g, col.b, a * 0.88), 6.0 * (1.0 - t * 0.55), false)
	draw_arc(pos, r * 0.64, 0.0, TAU, 12, Color(1.0, 1.0, 1.0, a * 0.78), 3.0 * (1.0 - t * 0.5), false)
	var k: int = 0
	while k < 4:
		var ca: float = ang + float(k) * TAU / 4.0 + variant * 0.5
		var dv: Vector2 = Vector2(cos(ca), sin(ca))
		draw_line(pos + dv * r * 0.42, pos + dv * r * (1.02 + 0.12 * float(k % 2)), Color(1.0, 1.0, 1.0, a * 0.55), 2.2, false)
		k += 1


## Перекрёстные искры металла (удары меча/парных клинков).
func _draw_cross_spark_shape(pos: Vector2, rad: float, col: Color, alpha: float, t: float, rot: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	var r: float = rad * (0.45 + 1.25 * t)
	var d1: Vector2 = Vector2(cos(rot + 0.78), sin(rot + 0.78))
	var d2: Vector2 = Vector2(cos(rot - 0.78), sin(rot - 0.78))
	var d3: Vector2 = Vector2(cos(rot + 1.57), sin(rot + 1.57))
	draw_line(pos - d1 * r, pos + d1 * r, Color(col.r, col.g, col.b, a * 0.75), 5.0, false)
	draw_line(pos - d2 * r, pos + d2 * r, Color(col.r, col.g, col.b, a * 0.75), 5.0, false)
	draw_line(pos - d1 * r * 0.72, pos + d1 * r * 0.72, Color(1.0, 1.0, 1.0, a * 0.95), 2.2, false)
	draw_line(pos - d2 * r * 0.72, pos + d2 * r * 0.72, Color(1.0, 1.0, 1.0, a * 0.95), 2.2, false)
	draw_line(pos - d3 * r * 0.40, pos + d3 * r * 0.40, Color(col.r, col.g, col.b, a * 0.6), 2.4, false)
	draw_circle(pos, 4.5 * (1.0 - t) + 1.4, Color(1.0, 1.0, 1.0, a * 0.95))

## Уникальные формы плодов (Вихрь, Разрез, Пламя, Лёд, Свет, Магма, Гром, Портал).
## Использует только предвыделенные буферы и примитивы — без аллокаций.
func _draw_fruit_shape(pos: Vector2, rad: float, col: Color, alpha: float, t: float, style_id: int, variant: float, ang: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	if style_id == 1:
		# Вихрь/воронка: закрученные спиральные дуги.
		var k: int = 0
		while k < 3:
			var rr: float = rad * (0.42 + float(k) * 0.25 + 0.28 * t)
			var sgn: float = 1.0 if k % 2 == 0 else -1.0
			var a0: float = ang + time * 4.2 * sgn + float(k) * 2.1 + variant * 0.9
			draw_arc(pos, rr, a0, a0 + PI * 1.25, 18, Color(col.r, col.g, col.b, a * 0.78), 5.2 - float(k) * 1.1, false)
			draw_arc(pos, rr * 0.86, a0 + 0.5, a0 + PI * 0.78, 12, Color(1.0, 1.0, 1.0, a * 0.55), 2.0, false)
			k += 1
	elif style_id == 2:
		# Перекрестные лезвия: три тонких диагональных разреза.
		var k2: int = 0
		while k2 < 3:
			var aa: float = ang + float(k2) * PI / 3.0 + 0.2 + variant * 0.4
			var rr2: float = rad * (0.66 + 0.48 * t)
			var dv2: Vector2 = Vector2(cos(aa), sin(aa))
			draw_line(pos - dv2 * rr2, pos + dv2 * rr2, Color(col.r, col.g, col.b, a * 0.55), 8.0, false)
			draw_line(pos - dv2 * rr2 * 0.86, pos + dv2 * rr2 * 0.86, Color(1.0, 1.0, 1.0, a * 0.9), 2.5, false)
			k2 += 1
	elif style_id == 3:
		# Пламя: языки огня вперёд по направлению.
		var k3: int = 0
		while k3 < 5:
			var off: float = (float(k3) - 2.0) * 0.20
			var th: float = ang + off
			var flen: float = rad * (0.62 + 0.44 * t) * (1.0 - absf(off) * 1.1)
			var dv3: Vector2 = Vector2(cos(th), sin(th))
			_tri_pts[0] = pos + Vector2(cos(th - 0.10), sin(th - 0.10)) * rad * 0.12
			_tri_pts[1] = pos + Vector2(cos(th + 0.10), sin(th + 0.10)) * rad * 0.12
			_tri_pts[2] = pos + dv3 * flen
			draw_colored_polygon(_tri_pts, Color(col.r, col.g, col.b, a * 0.72))
			draw_line(pos, pos + dv3 * flen * 0.86, Color(1.0, 0.90, 0.55, a * 0.82), 2.4, false)
			k3 += 1
	elif style_id == 4:
		# Лёд: шесть радиальных кристаллических шипов.
		var k4: int = 0
		while k4 < 6:
			var aa4: float = ang + float(k4) * TAU / 6.0 + 0.15 + variant * 0.22
			var dv4: Vector2 = Vector2(cos(aa4), sin(aa4))
			var pv4: Vector2 = Vector2(-dv4.y, dv4.x)
			var tip: Vector2 = pos + dv4 * rad * (0.72 + 0.38 * t)
			_quad_pts[0] = pos + dv4 * rad * 0.06
			_quad_pts[1] = pos + dv4 * rad * 0.18 + pv4 * rad * 0.14
			_quad_pts[2] = tip
			_quad_pts[3] = pos + dv4 * rad * 0.18 - pv4 * rad * 0.14
			draw_colored_polygon(_quad_pts, Color(col.r, col.g, col.b, a * 0.46))
			draw_line(pos + dv4 * rad * 0.10, tip, Color(1.0, 1.0, 1.0, a * 0.85), 2.2, false)
			k4 += 1
	elif style_id == 5:
		# Свет: восемь лучей и сияющее ядро.
		var k5: int = 0
		while k5 < 8:
			var aa5: float = ang + float(k5) * TAU / 8.0 + time * 0.4 + variant * 0.4
			var dv5: Vector2 = Vector2(cos(aa5), sin(aa5))
			var rl5: float = rad * (0.70 + 0.46 * t) * (1.0 if k5 % 2 == 0 else 0.70)
			draw_line(pos + dv5 * rad * 0.12, pos + dv5 * rl5, Color(col.r, col.g, col.b, a * 0.72), 4.6, false)
			draw_line(pos + dv5 * rad * 0.12, pos + dv5 * rl5, Color(1.0, 1.0, 0.92, a * 0.9), 1.8, false)
			k5 += 1
		draw_circle(pos, rad * 0.20 * (1.0 - t * 0.5), Color(1.0, 1.0, 0.90, a * 0.42))
	elif style_id == 6:
		# Магма: столб расплава и трещины у основания.
		var rw6: float = rad * 0.17
		var hh6: float = rad * (1.05 + 0.45 * t)
		draw_rect(Rect2(pos.x - rw6, pos.y - hh6, rw6 * 2.0, hh6), Color(col.r, col.g, col.b, a * 0.34))
		draw_line(pos, pos + Vector2(0.0, -hh6), Color(1.0, 0.74, 0.34, a * 0.86), 5.0, false)
		draw_line(pos + Vector2(-rw6 * 0.5, 0.0), pos + Vector2(-rw6 * 0.5, -hh6 * 0.8), Color(1.0, 0.86, 0.5, a * 0.6), 2.2, false)
		draw_line(pos + Vector2(rw6 * 0.5, 0.0), pos + Vector2(rw6 * 0.5, -hh6 * 0.72), Color(1.0, 0.86, 0.5, a * 0.6), 2.2, false)
		var k6: int = 0
		while k6 < 3:
			var aa6: float = ang + (float(k6) - 1.0) * 0.62
			var dv6: Vector2 = Vector2(cos(aa6), sin(aa6))
			draw_line(pos, pos + dv6 * rad * (0.68 + 0.32 * t), Color(1.0, 0.52, 0.20, a * 0.72), 3.2, false)
			k6 += 1
	elif style_id == 7:
		# Гром: ломаные радиальные разряды.
		var k7: int = 0
		while k7 < 3:
			var aa7: float = ang + float(k7) * TAU / 3.0 + 0.4 + variant * 0.5
			var dv7: Vector2 = Vector2(cos(aa7), sin(aa7))
			var pv7: Vector2 = Vector2(-dv7.y, dv7.x)
			var len7: float = rad * (0.78 + 0.40 * t)
			var q7: int = 0
			while q7 < 9:
				var f7: float = float(q7) / 8.0
				var jit7: float = (0.5 if q7 % 2 == 0 else -0.5) * rad * 0.13 * (1.0 - f7 * 0.4)
				_ribbon_pts[q7] = pos + dv7 * (len7 * (0.14 + f7 * 0.86)) + pv7 * jit7
				q7 += 1
			draw_polyline(_ribbon_pts, Color(col.r, col.g, col.b, a * 0.82), 4.6, false)
			draw_polyline(_ribbon_pts, Color(1.0, 1.0, 1.0, a * 0.9), 1.8, false)
			k7 += 1
	elif style_id == 8:
		# Портал: вытянутый овал с двумя вращающимися кольцами.
		var rx8: float = rad * 0.36 * (0.68 + 0.42 * t)
		var ry8: float = rad * 0.74 * (0.68 + 0.42 * t)
		var tilt: float = 0.0 if variant < 0.5 else 0.35
		var ct: float = cos(tilt)
		var stt: float = sin(tilt)
		var k8: int = 0
		while k8 < 17:
			var aa8: float = TAU * float(k8 % 16) / 16.0 + time * 1.8
			var lx: float = cos(aa8) * rx8
			var ly: float = sin(aa8) * ry8
			_oval_pts[k8] = pos + Vector2(lx * ct - ly * stt, lx * stt + ly * ct)
			k8 += 1
		draw_polyline(_oval_pts, Color(col.r, col.g, col.b, a * 0.86), 5.0, false)
		draw_polyline(_oval_pts, Color(1.0, 1.0, 1.0, a * 0.55), 1.8, false)
		var k9: int = 0
		while k9 < 17:
			var aa9: float = -TAU * float(k9 % 16) / 16.0 + time * 1.2 + 0.8
			var lx9: float = cos(aa9) * rx8 * 0.56
			var ly9: float = sin(aa9) * ry8 * 0.74
			_oval_pts[k9] = pos + Vector2(lx9 * ct - ly9 * stt, lx9 * stt + ly9 * ct)
			k9 += 1
		draw_polyline(_oval_pts, Color(col.r * 1.1, col.g * 1.1, col.b * 1.1, a * 0.62), 2.6, false)
	else:
		draw_arc(pos, rad * (0.4 + 0.5 * t), 0.0, TAU, 18, Color(col.r, col.g, col.b, a * 0.8), 4.0, false)







## X East: огненный круговорот — вращающиеся эллиптические кольца-воронка,
## поднимающиеся вверх, и три спиральных языка пламени. Три контрастных слоя.
func _draw_dragon_vortex(pos: Vector2, rad: float, col: Color, alpha: float, t: float, seed_v: float, sign_v: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	if a <= 0.004:
		return
	var pump: float = 0.72 + 0.36 * sin(t * PI)
	var rise: float = t * 26.0
	var rings: int = 4
	var k: int = 0
	while k < rings:
		var f: float = float(k) / float(rings - 1)
		var rr: float = rad * (1.0 - 0.60 * f) * pump
		var yoff: float = -f * rad * 1.25 - rise * f
		var spin: float = (t * 5.2 + f * 0.8) * sign_v + seed_v * 0.3
		var q: int = 0
		while q < 17:
			var ang: float = TAU * float(q % 16) / 16.0 + spin
			_dr_ov[q] = pos + Vector2(cos(ang) * rr, yoff + sin(ang) * rr * 0.34)
			q += 1
		draw_polyline(_dr_ov, Color(DR_OUTLINE.r, DR_OUTLINE.g, DR_OUTLINE.b, a * 0.72), 10.0 - 4.0 * f, false)
		draw_polyline(_dr_ov, Color(col.r, col.g, col.b, a * 0.88), 6.0 - 2.4 * f, false)
		draw_polyline(_dr_ov, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, a * 0.80), 2.2, false)
		k += 1
	var s: int = 0
	while s < 3:
		var base_ang: float = seed_v * 0.4 + float(s) * TAU / 3.0 + t * 6.4 * sign_v
		var q2: int = 0
		while q2 < 14:
			var f2: float = float(q2) / 13.0
			var rr2: float = rad * (1.0 - 0.68 * f2) * pump
			var y2: float = -f2 * rad * 1.32 - rise * f2
			var ang2: float = base_ang - f2 * 2.5
			_dr_pts[q2] = pos + Vector2(cos(ang2) * rr2, y2 + sin(ang2) * rr2 * 0.34)
			q2 += 1
		draw_polyline(_dr_pts, Color(DR_OUTLINE.r, DR_OUTLINE.g, DR_OUTLINE.b, a * 0.62), 9.0 * (1.0 - 0.45 * t), false)
		draw_polyline(_dr_pts, Color(col.r, col.g, col.b, a * 0.90), 5.4 * (1.0 - 0.45 * t), false)
		draw_polyline(_dr_pts, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, a * 0.85), 2.0 * (1.0 - 0.35 * t), false)
		s += 1
	var glow_p: Vector2 = pos + Vector2(0.0, -rise * 0.55 - 6.0)
	draw_circle(glow_p, rad * 0.42 * pump, Color(col.r, col.g, col.b, a * 0.22))
	draw_circle(glow_p, rad * 0.20 * pump, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, a * 0.40))


## Один слой вертикального столба пламени из выпуклых квадов (сегменты стекаются
## кверху, слегка извиваются и мерцают). Без самопересекающихся полигонов.
func _draw_dragon_column_layer(pos: Vector2, w: float, h: float, col: Color, a: float, seed_v: float) -> void:
	var segs: int = 9
	var k: int = 0
	while k < segs:
		var f0: float = float(k) / float(segs)
		var f1: float = float(k + 1) / float(segs)
		var w0: float = w * (1.0 - 0.62 * f0) * (0.86 + 0.20 * sin(time * 17.0 + seed_v + f0 * 6.5))
		var w1: float = w * (1.0 - 0.62 * f1) * (0.86 + 0.20 * sin(time * 17.0 + seed_v + f1 * 6.5))
		var y0: float = -h * f0
		var y1: float = -h * f1
		var sw0: float = sin(time * 9.0 + seed_v + f0 * 5.0) * w * 0.16 * f0
		var sw1: float = sin(time * 9.0 + seed_v + f1 * 5.0) * w * 0.16 * f1
		_quad_pts[0] = pos + Vector2(-w0 + sw0, y0)
		_quad_pts[1] = pos + Vector2(-w1 + sw1, y1)
		_quad_pts[2] = pos + Vector2(w1 + sw1, y1)
		_quad_pts[3] = pos + Vector2(w0 + sw0, y0)
		draw_colored_polygon(_quad_pts, Color(col.r, col.g, col.b, a))
		k += 1


## Вертикальный столб пламени/света: тёмный контур, цветное тело, жёлтое ядро,
## свечение у основания и вспышка на вершине.
func _draw_dragon_pillar(pos: Vector2, width: float, height: float, col: Color, alpha: float, t: float, seed_v: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	if a <= 0.004:
		return
	var grow: float = clampf(t * 5.0, 0.0, 1.0)
	var shrink: float = 1.0 - 0.45 * clampf((t - 0.68) / 0.32, 0.0, 1.0)
	var w: float = width * (0.75 + 0.25 * grow) * shrink
	var h: float = height * (0.45 + 0.55 * grow) * (1.0 - 0.25 * clampf((t - 0.75) / 0.25, 0.0, 1.0))
	draw_circle(pos + Vector2(0.0, -4.0), w * (1.9 + 0.7 * sin(time * 14.0 + seed_v)), Color(col.r, col.g, col.b, a * 0.22))
	_draw_dragon_column_layer(pos, w * 1.35, h, DR_OUTLINE, a * 0.72, seed_v)
	_draw_dragon_column_layer(pos, w, h, col, a * 0.90, seed_v)
	_draw_dragon_column_layer(pos, w * 0.46, h * 0.92, DR_CORE, a * 0.92, seed_v)
	var top: Vector2 = pos + Vector2(0.0, -h)
	draw_circle(top, w * 0.85, Color(col.r, col.g, col.b, a * 0.38))
	draw_circle(top, w * 0.42, Color(DR_CORE.r, DR_CORE.g, DR_CORE.b, a * 0.82))


## C East финал: фиолетово-белая вспышка, расширяющиеся кольца, облако,
## 16-лучевая звезда, ромбы-осколки и золотые искры. Всё на предвыделенных буферах.
func _draw_dragon_purple_burst(pos: Vector2, rad: float, alpha: float, t: float, seed_v: float) -> void:
	var a: float = clampf(alpha, 0.0, 1.0)
	if a <= 0.004:
		return
	var ease_o: float = 1.0 - (1.0 - t) * (1.0 - t)
	var expand: float = rad * (0.25 + 0.95 * ease_o)
	# 1) Яркая вспышка в ядре.
	var flash_r: float = rad * (0.55 + 0.75 * ease_o)
	draw_circle(pos, flash_r, Color(DR_PURPLE.r, DR_PURPLE.g, DR_PURPLE.b, a * 0.32 * (1.0 - t * 0.5)))
	draw_circle(pos, flash_r * 0.62, Color(DR_PURPLE_HI.r, DR_PURPLE_HI.g, DR_PURPLE_HI.b, a * 0.46 * (1.0 - t * 0.4)))
	if t < 0.42:
		var fa: float = (1.0 - t / 0.42) * a
		draw_circle(pos, rad * (0.30 + 0.85 * t / 0.42), Color(1.0, 0.97, 1.0, fa * 0.62))
	# 2) Расширяющиеся кольца.
	var ring1: float = expand * 1.05
	draw_arc(pos, ring1, 0.0, TAU, 20, Color(DR_PURPLE_HI.r, DR_PURPLE_HI.g, DR_PURPLE_HI.b, a * 0.86), 9.0 * (1.0 - t * 0.5), false)
	draw_arc(pos, ring1, 0.0, TAU, 20, Color(1.0, 0.98, 1.0, a * 0.82), 3.4 * (1.0 - t * 0.5), false)
	draw_arc(pos, ring1 * 0.66, time * 1.8, time * 1.8 + TAU * 0.86, 16, Color(DR_PURPLE.r, DR_PURPLE.g, DR_PURPLE.b, a * 0.72), 5.0 * (1.0 - t * 0.4), false)
	# 3) Клубящееся облако из 6 долей.
	var cl: int = 0
	while cl < 6:
		var ca: float = seed_v + float(cl) * TAU / 6.0 + t * 0.5
		var cd: float = expand * (0.28 + 0.30 * float(cl % 2))
		var cp: Vector2 = pos + Vector2(cos(ca), sin(ca) * 0.82) * cd
		var cr: float = rad * (0.30 + 0.22 * t) * (0.85 + 0.16 * float(cl % 3))
		draw_circle(cp, cr, Color(DR_PURPLE_DEEP.r, DR_PURPLE_DEEP.g, DR_PURPLE_DEEP.b, a * 0.34))
		draw_circle(cp, cr * 0.68, Color(DR_PURPLE.r, DR_PURPLE.g, DR_PURPLE.b, a * 0.26))
		cl += 1
	# 4) Звезда из 16 лучей (8 длинных, 8 коротких).
	var rays: int = 16
	var ri: int = 0
	while ri < rays:
		var ra: float = seed_v + float(ri) * TAU / float(rays) + t * 0.35
		var rlen: float = expand * (1.25 if ri % 2 == 0 else 0.86) * (1.0 - 0.20 * t)
		var dv: Vector2 = Vector2(cos(ra), sin(ra))
		var inner: Vector2 = pos + dv * (rad * 0.16)
		var outer: Vector2 = pos + dv * rlen
		draw_line(inner, outer, Color(DR_PURPLE.r, DR_PURPLE.g, DR_PURPLE.b, a * 0.72), 8.0 * (1.0 - t * 0.55), false)
		draw_line(inner, outer, Color(DR_PURPLE_HI.r, DR_PURPLE_HI.g, DR_PURPLE_HI.b, a * 0.90), 3.8 * (1.0 - t * 0.55), false)
		if ri % 2 == 0:
			draw_line(inner, outer, Color(1.0, 0.98, 1.0, a * 0.88), 1.6, false)
		ri += 1
	# 5) Ромбы-осколки, разлетающиеся от центра.
	var shards: int = 10
	var si: int = 0
	while si < shards:
		var sa: float = seed_v * 1.7 + float(si) * TAU / float(shards) + 0.3
		var sd: float = rad * (0.30 + 0.95 * ease_o) * (0.82 + 0.14 * float(si % 3))
		var sp: Vector2 = pos + Vector2(cos(sa), sin(sa) * 0.92) * sd
		var sz: float = rad * 0.075 * (1.0 - 0.55 * t) * (1.0 + 0.4 * float(si % 2))
		var rot: float = sa + t * 4.0 + float(si)
		var dvec: Vector2 = Vector2(cos(rot), sin(rot))
		var pvec: Vector2 = Vector2(-dvec.y, dvec.x)
		_quad_pts[0] = sp + dvec * sz
		_quad_pts[1] = sp + pvec * sz * 0.55
		_quad_pts[2] = sp - dvec * sz
		_quad_pts[3] = sp - pvec * sz * 0.55
		draw_colored_polygon(_quad_pts, Color(DR_PURPLE_DEEP.r, DR_PURPLE_DEEP.g, DR_PURPLE_DEEP.b, a * 0.80))
		_quad_pts[0] = sp + dvec * sz * 0.72
		_quad_pts[1] = sp + pvec * sz * 0.38
		_quad_pts[2] = sp - dvec * sz * 0.72
		_quad_pts[3] = sp - pvec * sz * 0.38
		draw_colored_polygon(_quad_pts, Color(DR_PURPLE_HI.r, DR_PURPLE_HI.g, DR_PURPLE_HI.b, a * 0.94))
		if si % 3 == 0:
			draw_circle(sp, sz * 0.28, Color(1.0, 0.98, 1.0, a * 0.92))
		si += 1
	# 6) Золотые искры по орбитам.
	var gs: int = 8
	var gi: int = 0
	while gi < gs:
		var ga: float = seed_v * 0.7 + float(gi) * TAU / float(gs) + t * 2.6
		var gd: float = rad * (0.22 + 0.86 * ease_o)
		var gp: Vector2 = pos + Vector2(cos(ga), sin(ga) * 0.88) * gd
		var gsz: float = rad * 0.028 * (1.0 - 0.4 * t) * (0.8 + 0.5 * float(gi % 3))
		draw_circle(gp, gsz * 2.2, Color(DR_GOLD.r, DR_GOLD.g, DR_GOLD.b, a * 0.25))
		draw_circle(gp, gsz, Color(1.0, 0.94, 0.72, a * 0.92))
		gi += 1
	draw_circle(pos, rad * 0.16 * (1.0 - 0.5 * t), Color(1.0, 0.98, 1.0, a * 0.90))
