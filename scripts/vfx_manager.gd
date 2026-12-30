class_name VfxManager
extends Node2D

## Единый менеджер VFX: жёсткий пул до 32 эффектов и 12 цифр урона.
## Все данные лежат в предвыделенных packed-массивах; _draw() не создаёт
## массивов и словарей. При пустом пуле _process автоматически отключается.

const MAX_VFX := 32
const MAX_NUMBERS := 12
const MAX_SPRITES := 16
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

var game: SkySeaMain = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var time: float = 0.0
var was_active: bool = false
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
	_alloc_pools()
	_alloc_sprites()
	_font = ThemeDB.fallback_font


func setup(main_ref: SkySeaMain) -> void:
	game = main_ref
	rng.randomize()
	if _kind.size() != MAX_VFX:
		_alloc_pools()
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
		for i in range(MAX_SPRITES):
			var sp: Sprite2D = Sprite2D.new()
			sp.visible = false
			sp.centered = true
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			add_child(sp)
			_sprites.append(sp)
	_spr_tex.resize(MAX_SPRITES)
	_spr_frames.resize(MAX_SPRITES)
	_spr_life.resize(MAX_SPRITES)
	_spr_lmax.resize(MAX_SPRITES)
	_spr_scale.resize(MAX_SPRITES)
	_spr_layer.resize(MAX_SPRITES)
	_spr_tint.resize(MAX_SPRITES)
	for i in range(MAX_SPRITES):
		_spr_tex[i] = null
		_spr_frames[i] = 0
		_spr_life[i] = 0.0
		_spr_lmax[i] = 1.0
		_spr_scale[i] = 1.0
		_spr_layer[i] = 0
		_spr_tint[i] = Color.WHITE
		_sprites[i].visible = false


func _cancel_sprites() -> void:
	for i in range(_sprites.size()):
		_spr_frames[i] = 0
		_spr_life[i] = 0.0
		if is_instance_valid(_sprites[i]):
			_sprites[i].visible = false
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
	_seed.resize(MAX_VFX)
	_col.resize(MAX_VFX)
	for i in range(MAX_VFX):
		_kind[i] = 0
		_life[i] = 0.0
	_next_vfx = 0
	_n_pos.resize(MAX_NUMBERS)
	_n_life.resize(MAX_NUMBERS)
	_n_lmax.resize(MAX_NUMBERS)
	_n_size.resize(MAX_NUMBERS)
	_n_vx.resize(MAX_NUMBERS)
	_n_col.resize(MAX_NUMBERS)
	_n_text.resize(MAX_NUMBERS)
	for i in range(MAX_NUMBERS):
		_n_life[i] = 0.0
		_n_text[i] = ""
	_next_num = 0
	_num_active = 0


func _wake() -> void:
	if not is_processing():
		set_process(true)
	if not visible:
		visible = true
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
	_seed[idx] = rng.randf_range(0.0, 10.0)
	_col[idx] = color
	return idx


func spawn_burst(pos: Vector2, color: Color, count: int = 12, speed: float = 220.0, radius: float = 4.5) -> void:
	_wake()
	var n: int = mini(count, MAX_VFX)
	for i in range(n):
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(speed * 0.35, speed)
		var life: float = rng.randf_range(0.28, 0.62)
		var idx: int = _alloc_slot(K_PARTICLE, pos + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0)), color, radius * rng.randf_range(0.65, 1.25), life)
		_vel[idx] = Vector2(cos(ang), sin(ang)) * spd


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


func spawn_slash(pos: Vector2, angle: float, color: Color, radius: float = 130.0, arc: float = 1.2, life: float = 0.22) -> void:
	_wake()
	var idx: int = _alloc_slot(K_SLASH, pos, color, radius, life)
	_ang[idx] = angle
	_arc[idx] = arc
	_aux[idx] = 9.0
	if not _in_fruit_vfx and game != null and is_instance_valid(game) and game.player != null:
		var p_ref: Player = game.player
		var s_id: String = "fight"
		if p_ref.active_slot == "sword" and p_ref.equipped_sword != "":
			s_id = p_ref.equipped_sword
		elif p_ref.active_slot == "fruit" and p_ref.current_fruit != "":
			s_id = p_ref.current_fruit
		var s_dir: Vector2 = Vector2(cos(angle), sin(angle))
		_play_sprite_layers(s_id, 0, pos, s_dir, radius * 1.15, color)


func spawn_bolt(from: Vector2, to: Vector2, color: Color, life: float = 0.24) -> void:
	_wake()
	var idx: int = _alloc_slot(K_BOLT, from, color, 5.0, life)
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


func spawn_fruit_vfx(fruit_id: String, slot: int, origin: Vector2, dir: Vector2, radius: float, color: Color) -> void:
	_wake()
	var d: Vector2 = dir
	if d.length() < 0.05:
		d = Vector2.RIGHT
	d = d.normalized()
	var ang: float = d.angle()
	var scale_f: float = 1.0 + float(slot) * 0.22
	var rr: float = radius * scale_f
	var prev_in_fruit: bool = _in_fruit_vfx
	_in_fruit_vfx = true
	match fruit_id:
		"whirlwind":
			spawn_ring(origin, color, rr * 1.05, 0.36)
			spawn_slash(origin, ang + time * 2.0, color.lightened(0.25), rr * 0.92, 1.75, 0.30)
			spawn_slash(origin, ang + time * 2.0 + PI, color.lightened(0.10), rr * 0.76, 1.45, 0.26)
			spawn_burst(origin, color, 8 + slot * 3, 220.0, 3.6)
		"slash":
			spawn_slash(origin + d * 24.0, ang, color.lightened(0.30), rr, 1.15, 0.22)
			spawn_slash(origin + d * 18.0, ang + 1.57, color, rr * 0.82, 0.95, 0.24)
			if slot >= 1:
				spawn_slash(origin + d * 14.0, ang - 1.57, color.lightened(0.18), rr * 0.68, 0.85, 0.24)
			spawn_burst(origin + d * 34.0, color, 6 + slot * 2, 190.0, 3.2)
		"flame":
			spawn_ring(origin + d * 30.0, color, rr * 0.86, 0.30)
			spawn_slash(origin + d * 16.0, ang, Color("#FFD36E"), rr * 0.92, 0.9, 0.28)
			spawn_burst(origin + d * 38.0, color, 9 + slot * 3, 250.0, 4.2)
			for k in range(3 + slot):
				var a2: float = ang + (float(k) - float(1 + slot) * 0.5) * 0.42
				spawn_bolt(origin + d * 20.0, origin + Vector2(cos(a2), sin(a2)) * rr * 0.9, Color("#FFB35C"), 0.24)
		"ice":
			spawn_ring(origin, color, rr * 0.95, 0.40)
			spawn_ring(origin, Color("#EAFBFF"), rr * 0.58, 0.30)
			for k in range(5 + slot * 2):
				var ia: float = ang + float(k) * TAU / float(5 + slot * 2) + rng.randf_range(-0.2, 0.2)
				spawn_bolt(origin + Vector2(cos(ia), sin(ia)) * rr * 0.25, origin + Vector2(cos(ia), sin(ia)) * rr * 0.98, Color("#D8F6FF"), 0.28)
			spawn_burst(origin, color, 8 + slot * 2, 180.0, 3.0)
		"light":
			spawn_shockwave(origin, color, rr * 1.15, 0.42)
			spawn_ring(origin, Color("#FFFBE2"), rr * 0.72, 0.32)
			spawn_slash(origin + d * 22.0, ang, Color("#FFF7CC"), rr * 1.1, 0.75, 0.25)
			spawn_burst(origin, color, 10 + slot * 3, 230.0, 3.4)
		"magma":
			spawn_shockwave(origin, color, rr * 1.05, 0.46)
			spawn_ring(origin, Color("#FFD36E"), rr * 0.7, 0.34)
			spawn_burst(origin, color, 12 + slot * 4, 280.0, 4.6)
			spawn_burst(origin, Color("#FFC04D"), 5 + slot * 2, 160.0, 3.4)
		"thunder":
			spawn_ring(origin, color, rr * 1.0, 0.34)
			spawn_shockwave(origin, color.lightened(0.20), rr * 0.92, 0.38)
			for k in range(2 + slot):
				var ta: float = rng.randf_range(0.0, TAU)
				var tp: Vector2 = origin + Vector2(cos(ta), sin(ta)) * rng.randf_range(rr * 0.45, rr * 1.05)
				spawn_bolt(tp + Vector2(rng.randf_range(-18.0, 18.0), -rr * 0.85), tp, Color("#F4ECFF"), 0.26)
			spawn_burst(origin, color, 8 + slot * 2, 240.0, 3.2)
		"portal":
			spawn_ring(origin, Color("#C9B8FF"), rr * 1.05, 0.44)
			spawn_shockwave(origin, color, rr * 0.88, 0.40)
			spawn_ring(origin, Color("#F0E8FF"), rr * 0.55, 0.30)
			spawn_afterimage_pair(origin + d * 12.0, d, color.lightened(0.18), rr * 0.28)
			spawn_burst(origin, color, 10 + slot * 2, 210.0, 3.4)
		_:
			spawn_ring(origin, color, rr * 0.9, 0.34)
			spawn_burst(origin, color, 8 + slot * 2, 200.0, 3.4)
	if not prev_in_fruit:
		_play_sprite_layers(fruit_id, slot, origin + d * 24.0, d, rr * 1.5, color)
	_in_fruit_vfx = prev_in_fruit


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
	# Не более 16 цифр одновременно: кольцевой буфер перезаписывает самую старую.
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
		var cur_slot: String = game.player.active_slot
		if cur_slot != _last_slot:
			if _last_slot != "":
				_cancel_sprites()
			_last_slot = cur_slot
	var any_spr: bool = false
	for i in range(_sprites.size()):
		if _spr_frames[i] <= 0:
			continue
		var sp: Sprite2D = _sprites[i]
		var sl: float = _spr_life[i] + delta
		_spr_life[i] = sl
		var lm: float = _spr_lmax[i]
		if sl >= lm:
			_spr_frames[i] = 0
			if is_instance_valid(sp):
				sp.visible = false
			continue
		any_spr = true
		var st: float = sl / lm
		var frames: Array = _spr_tex[i]
		if not frames.is_empty() and is_instance_valid(sp):
			var fi: int = clampi(int(st * float(frames.size())), 0, frames.size() - 1)
			sp.texture = frames[fi] as Texture2D
			var sc: float = _spr_scale[i] * (1.0 + st * 0.18)
			sp.scale = Vector2(sc, sc)
			var tc: Color = _spr_tint[i]
			tc.a = clampf((1.0 - st) * 1.6, 0.0, 1.0) * _spr_tint[i].a
			sp.modulate = tc
	var any_vfx: bool = false
	for i in range(MAX_VFX):
		var k: int = _kind[i]
		if k == 0:
			continue
		var life: float = _life[i] - delta
		_life[i] = life
		if life <= 0.0:
			_kind[i] = 0
			continue
		any_vfx = true
		match k:
			K_PARTICLE:
				var v: Vector2 = _vel[i].move_toward(Vector2.ZERO, 280.0 * delta)
				_vel[i] = v
				_pos[i] = _pos[i] + v * delta
			K_SPARK:
				var v2: Vector2 = _vel[i].move_toward(Vector2.ZERO, 40.0 * delta)
				_vel[i] = v2
				_pos[i] = _pos[i] + v2 * delta
			K_OBSIDIAN:
				_pos[i] = _pos[i] + Vector2(0.0, -12.0 * delta)
			K_AFTERIMAGE:
				_pos[i] = _pos[i] + Vector2(0.0, 0.0)
			_:
				pass
	var any_num: bool = false
	if _num_active > 0 or _n_life.size() == MAX_NUMBERS:
		for i in range(MAX_NUMBERS):
			var nl: float = _n_life[i]
			if nl <= 0.0:
				continue
			nl -= delta
			_n_life[i] = nl
			if nl > 0.0:
				any_num = true
				_n_pos[i] = _n_pos[i] + Vector2(_n_vx[i] * delta, -52.0 * delta)
	var has_proj: bool = game != null and is_instance_valid(game) and not game.projectiles.is_empty()
	var active: bool = any_vfx or any_num or has_proj or any_spr
	if active or was_active:
		queue_redraw()
	was_active = active
	if not active:
		set_process(false)
		visible = false


func _draw() -> void:
	if _kind.size() == MAX_VFX:
		if game != null and is_instance_valid(game):
			for proj in game.projectiles:
				var ppos: Vector2 = proj["pos"] as Vector2
				var pcol: Color = proj["color"] as Color
				var prad: float = float(proj.get("radius", 18.0))
				var glow: Color = pcol
				glow.a = 0.24
				draw_circle(ppos, prad * 1.9, glow)
				draw_circle(ppos, prad, pcol)
				var core: Color = pcol.lightened(0.45)
				draw_circle(ppos + Vector2(-prad * 0.25, -prad * 0.25), prad * 0.38, core)
		for i in range(MAX_VFX):
			var k: int = _kind[i]
			if k == 0:
				continue
			var t: float = 1.0 - _life[i] / _lmax[i]
			var col: Color = _col[i]
			var pos: Vector2 = _pos[i]
			var rad: float = _rad[i]
			match k:
				K_PARTICLE:
					col.a = clampf(_life[i] / _lmax[i], 0.0, 1.0)
					draw_circle(pos, rad * (0.4 + col.a * 0.6), col)
				K_SPARK:
					col.a = (1.0 - t) * 0.9
					var tw: float = 0.7 + 0.3 * sin(time * 16.0 + _seed[i])
					draw_circle(pos, rad * (1.0 - t * 0.5) * tw, col)
					draw_circle(pos, rad * 2.1 * tw, Color(col.r, col.g, col.b, col.a * 0.22))
				K_RING:
					col.a = (1.0 - t) * 0.9
					var r: float = rad * (0.25 + 0.75 * t)
					draw_arc(pos, r, 0.0, TAU, 36, col, _aux[i] * (1.0 - t * 0.6), true)
				K_SHOCKWAVE:
					col.a = (1.0 - t) * 0.72
					var sr: float = rad * (0.18 + 0.82 * t)
					draw_arc(pos, sr, 0.0, TAU, 40, col, _aux[i] * (1.0 - t * 0.75), true)
					var inner: float = sr * 0.72
					draw_arc(pos, inner, 0.0, TAU, 30, Color(col.r, col.g, col.b, col.a * 0.6), _aux[i] * 0.5 * (1.0 - t * 0.7), true)
					draw_circle(pos, rad * 0.16 * (1.0 - t), Color(1.0, 1.0, 1.0, (1.0 - t) * 0.35))
				K_SLASH:
					col.a = (1.0 - t) * 0.95
					var ang: float = _ang[i]
					var a: float = _arc[i]
					var r2: float = rad * (0.7 + 0.35 * t)
					draw_arc(pos, r2, ang - a * 0.5, ang + a * 0.5, 20, col, _aux[i] * (1.0 - t * 0.5), true)
					draw_arc(pos, r2 * 0.82, ang - a * 0.35, ang + a * 0.35, 16, col, _aux[i] * 0.38, true)
					draw_arc(pos, r2 * 0.62, ang - a * 0.22, ang + a * 0.22, 12, Color(1.0, 1.0, 1.0, col.a * 0.6), _aux[i] * 0.25, true)
				K_BOLT:
					col.a = 1.0 - t * 0.65
					var from: Vector2 = pos
					var to: Vector2 = _pos2[i]
					var s: float = _seed[i]
					var prev: Vector2 = from
					for q in range(1, 6):
						var f: float = float(q) / 5.0
						var p: Vector2 = from.lerp(to, f)
						if q < 5:
							p += Vector2(sin(s + float(q) * 2.3), cos(s * 1.7 + float(q) * 1.9)) * 14.0
						draw_line(prev, p, col, 5.0 * (1.0 - t * 0.4), true)
						draw_line(prev, p, Color(1.0, 1.0, 1.0, col.a * 0.75), 2.0, true)
						prev = p
					draw_circle(to, 13.0 * (1.0 - t * 0.4), col)
				K_OBSIDIAN:
					var oa: float = clampf(_life[i] / _lmax[i], 0.0, 1.0)
					var ocol: Color = Color(0.07, 0.05, 0.12, oa * 0.62)
					draw_circle(pos, rad * (0.6 + 0.5 * t), ocol)
					draw_circle(pos + Vector2(_aux[i] * 14.0, 3.0), rad * (0.42 + 0.35 * t), Color(0.02, 0.02, 0.05, oa * 0.55))
					draw_circle(pos + Vector2(-_aux[i] * 8.0, -6.0), rad * 0.34, Color(0.32, 0.20, 0.52, oa * 0.45))
				K_INSTINCT:
					col.a = (1.0 - t) * 0.9
					var ir: float = rad * (0.55 + 0.55 * t)
					draw_arc(pos, ir, time * 4.0, time * 4.0 + TAU * 0.82, 28, col, _aux[i] * (1.0 - t * 0.5), true)
					draw_arc(pos, ir * 0.74, -time * 5.0, -time * 5.0 + TAU * 0.64, 22, Color(1.0, 1.0, 1.0, col.a * 0.8), 2.4, true)
				K_AFTERIMAGE:
					col.a = clampf(_life[i] / _lmax[i], 0.0, 1.0) * 0.42
					var fdir: Vector2 = _pos2[i]
					var lean: float = fdir.x * 4.0
					var sx: float = -fdir.x * 5.0
					draw_circle(pos + Vector2(lean, 4.0), rad * 0.92, col)
					draw_circle(pos + Vector2(lean + sx, -10.0), rad * 0.78, col)
					draw_circle(pos + Vector2(lean + sx, 16.0), rad * 0.74, col)
					draw_circle(pos + Vector2(lean + sx, -28.0), rad * 0.58, col)
					draw_line(pos + Vector2(lean + sx - rad * 0.7, -4.0), pos + Vector2(lean + sx + rad * 0.7, 6.0), Color(1.0, 1.0, 1.0, col.a * 1.8), 4.0, true)
				K_FRUIT_RING:
					col.a = (1.0 - t) * 0.85
					var fr: float = rad * (0.4 + 0.6 * t)
					draw_arc(pos, fr, _ang[i] + time * 3.0, _ang[i] + time * 3.0 + PI * 1.4, 24, col, 5.0 * (1.0 - t * 0.5), true)
					draw_arc(pos, fr * 0.7, -time * 4.0, -time * 4.0 + PI * 1.1, 18, Color(1.0, 1.0, 1.0, col.a * 0.7), 2.5, true)
				K_COMBO:
					# Вспышка стыковки комбо: яркое кольцо и скрещенные лучи.
					col.a = clampf((1.0 - t) * 1.15, 0.0, 1.0)
					var cr: float = rad * (0.35 + 0.65 * t)
					var rot: float = _ang[i] + t * 1.4
					draw_circle(pos, cr * 0.24 * (1.0 - t), Color(1.0, 1.0, 1.0, col.a * 0.55))
					draw_arc(pos, cr, rot, rot + TAU, 28, col, 4.5 * (1.0 - t * 0.55), true)
					draw_arc(pos, cr * 0.62, -rot, -rot + TAU, 20, Color(col.r, col.g, col.b, col.a * 0.7), 2.4, true)
					var dx: Vector2 = Vector2(cos(rot), sin(rot)) * cr * 0.88
					var dy: Vector2 = Vector2(-dx.y, dx.x)
					draw_line(pos - dx, pos + dx, Color(1.0, 1.0, 0.92, col.a * 0.9), 3.0, true)
					draw_line(pos - dy, pos + dy, Color(col.r, col.g, col.b, col.a * 0.85), 2.6, true)
				_:
					pass
	if _n_life.size() == MAX_NUMBERS:
		var fnt: Font = _font if _font != null else ThemeDB.fallback_font
		for i in range(MAX_NUMBERS):
			var nl: float = _n_life[i]
			if nl <= 0.0:
				continue
			var t4: float = 1.0 - nl / _n_lmax[i]
			var col4: Color = _n_col[i]
			var pop: float = 1.0 + 0.28 * maxf(0.0, 1.0 - t4 * 5.0)
			col4.a = clampf(1.0 - t4 * 0.85, 0.0, 1.0)
			var fsize: int = int(_n_size[i] * pop)
			var ppos2: Vector2 = _n_pos[i]
			var out_col: Color = Color(0.03, 0.10, 0.17, col4.a * 0.65)
			draw_string(fnt, ppos2 + Vector2(-44.0, 0.0), _n_text[i], HORIZONTAL_ALIGNMENT_CENTER, 88.0, fsize, out_col)
			draw_string(fnt, ppos2 + Vector2(-44.0, -1.5), _n_text[i], HORIZONTAL_ALIGNMENT_CENTER, 88.0, fsize, col4)
