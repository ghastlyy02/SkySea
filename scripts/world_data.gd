class_name WorldData
extends RefCounted

## Единая data-driven карта Первого моря: 14 локаций, уровни 1–700.

static var _islands_cache: Array[Dictionary] = []
static var _islands_cache_ready: bool = false
static var _islands_by_id: Dictionary = {}
static var _compass_cache: Dictionary = {}
static var _palette_cache: Dictionary = {}

const WORLD_SCALE := 4.0
const ISLAND_RADIUS_MIN := 1800.0
const ISLAND_RADIUS_MAX := 2350.0
const LAYOUT_SCALE := 1.6
const PROP_LAYOUT_SCALE := 1.8
const NPC_LAYOUT_SCALE := 1.8
const HUB_RADIUS := 500.0
const GLADE_RADIUS := 290.0
const GLADE_DIST_FACTOR := 0.58
const BOSS_ARENA_RADIUS := 250.0
const BOSS_DIST_FACTOR := 0.86
const DOCK_ZONE_PAD := 540.0


static func palette() -> Dictionary:
	if not _palette_cache.is_empty():
		return _palette_cache
	_palette_cache = {
		"ocean": Color("#1273B8"),
		"ocean_deep": Color("#0D5B99"),
		"ocean_teal": Color("#1E96D6"),
		"wave": Color("#38B6E8"),
		"foam": Color("#EBF8FF"),
		"card": Color("#0A0B0E"),
		"nested": Color("#14161C"),
		"active": Color("#232733"),
		"on_active": Color("#F5F7FA"),
		"text": Color("#F5F7FA"),
		"muted": Color("#9AA3B2"),
		"accent": Color("#F5F7FA"),
		"on_accent": Color("#0A0B0E"),
		"azure": Color("#7CE8FF"),
		"shadow": Color(0.0, 0.0, 0.0, 0.42),
		"overlay": Color(0.0, 0.0, 0.0, 0.55),
		"good": Color("#7DE2A8"),
		"danger": Color("#FF7B7B"),
		"xp": Color("#7CE8FF")
	}
	return _palette_cache


static func dock_direction(island: Dictionary) -> Vector2:
	var raw: Vector2 = island.get("dock_dir", Vector2(1.0, 0.2))
	if raw.length() < 0.01:
		return Vector2.RIGHT
	return raw.normalized()


static func dock_start(island: Dictionary) -> Vector2:
	var center: Vector2 = island.get("pos", Vector2.ZERO)
	var radius: float = float(island.get("radius", 420.0))
	return center + dock_direction(island) * radius * 0.80


static func dock_end(island: Dictionary) -> Vector2:
	var center: Vector2 = island.get("pos", Vector2.ZERO)
	var radius: float = float(island.get("radius", 420.0))
	return center + dock_direction(island) * (radius + 155.0)


static func target_for_level(level: int, islands_list: Array[Dictionary], origin: Vector2) -> Dictionary:
	var containing: Array[Dictionary] = []
	for island in islands_list:
		var lo: int = int(island.get("level_min", 1))
		var hi: int = int(island.get("level_max", 700))
		if level >= lo and level <= hi:
			containing.append(island)
	if not containing.is_empty():
		var best: Dictionary = containing[0]
		var best_dist: float = origin.distance_to(containing[0]["pos"] as Vector2)
		for island in containing:
			var d: float = origin.distance_to(island["pos"] as Vector2)
			if d < best_dist:
				best = island
				best_dist = d
		return best
	var next_best: Dictionary = {}
	var next_score: float = INF
	for island in islands_list:
		var lo2: int = int(island.get("level_min", 1))
		if lo2 > level:
			var score: float = float(lo2 - level) * 10000.0 + origin.distance_to(island["pos"] as Vector2) * 0.01
			if score < next_score:
				next_score = score
				next_best = island
	if not next_best.is_empty():
		return next_best
	return islands_list[islands_list.size() - 1]


## Умный компас: первый остров в отсортированном по уровню списке,
## чей диапазон [level_min; level_max] содержит уровень игрока.
## Если игрок перерос все острова — возвращается последний остров списка.
static func compass_target(level: int, islands_list: Array[Dictionary]) -> Dictionary:
	if islands_list.is_empty():
		return {}
	var cache_key: int = level * 31 + islands_list.size()
	if _compass_cache.has(cache_key):
		return _compass_cache[cache_key] as Dictionary
	var sorted_list: Array[Dictionary] = islands_list.duplicate()
	sorted_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: int = int(a.get("level_min", 1))
		var lb: int = int(b.get("level_min", 1))
		if la != lb:
			return la < lb
		return int(a.get("level_max", 700)) < int(b.get("level_max", 700))
	)
	var last_over: Dictionary = {}
	for island in sorted_list:
		var lo: int = int(island.get("level_min", 1))
		var hi: int = int(island.get("level_max", 700))
		if lo <= level and level <= hi:
			_compass_cache[cache_key] = island
			return island
		if lo <= level:
			last_over = island
	if not last_over.is_empty():
		_compass_cache[cache_key] = last_over
		return last_over
	_compass_cache[cache_key] = sorted_list[0]
	return sorted_list[0]


## Союзные игроку бойцы: с фракцией «Пират» не трогаем бандитов,
## с фракцией «Дозорный» — новобранцев. Остальные виды врагов враждебны всем.
static func kind_aligned(kind: String, faction: String) -> bool:
	if faction == "Пират":
		return kind == "bandit"
	if faction == "Дозорный":
		return kind == "recruit"
	return false


## Повторяемые квесты NPC острова: оффер на обычных врагов и отдельный
## оффер на каждого босса. Список не блокируется после выполнения.
static func quest_offers(island: Dictionary) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	if island.is_empty():
		return offers
	var island_id: String = String(island.get("id", ""))
	var quest: Dictionary = island.get("quest", {}) as Dictionary
	var enemies: Array = island.get("enemies", []) as Array
	if not enemies.is_empty():
		var kinds: Array[String] = []
		var total: int = 0
		var max_level: int = 1
		var total_xp: float = 0.0
		var total_coins: int = 0
		for raw in enemies:
			var ed: Dictionary = raw as Dictionary
			var k: String = String(ed.get("kind", "enemy"))
			if not kinds.has(k):
				kinds.append(k)
			var c: int = maxi(1, int(ed.get("count", 1)))
			var lv: int = maxi(5, int(ed.get("level", 5)))
			total += c
			max_level = maxi(max_level, lv)
			total_xp += float(int(28.0 + pow(float(lv), 1.38) * 5.2)) * float(c)
			total_coins += int(20.0 + float(lv) * 11.0) * c
		var title: String = String(quest.get("title", "Зачистка острова"))
		var desc: String = String(quest.get("desc", "Победите врагов острова."))
		if island_id == "start":
			title = "Кошачья разминка"
			desc = "Победите боевых котов Lv. 5 на стартовом острове."
		offers.append({
			"id": "mob",
			"island_id": island_id,
			"type": "mob",
			"title": title,
			"desc": desc,
			"target_kinds": kinds,
			"count": maxi(1, total),
			"level": max_level,
			"xp_reward": int(total_xp * 1.25) + 60,
			"coin_reward": total_coins + 40
		})
	var bosses: Array = island.get("bosses", []) as Array
	for raw_b in bosses:
		var bd: Dictionary = raw_b as Dictionary
		var bk: String = String(bd.get("kind", "boss"))
		var bn: String = String(bd.get("name", "Босс"))
		var bc: int = maxi(1, int(bd.get("count", 1)))
		var blv: int = maxi(5, int(bd.get("level", 5)))
		var bxp: float = float(int(28.0 + pow(float(blv), 1.38) * 5.2)) * float(bc)
		var bcoins: int = int(20.0 + float(blv) * 11.0) * bc
		var btitle: String = "Босс: %s" % bn
		if island_id == "start" and bk == "cat_boss":
			btitle = "Кот-главарь"
		var b_kinds: Array[String] = [bk]
		offers.append({
			"id": "boss_%s" % bk,
			"island_id": island_id,
			"type": "boss",
			"title": btitle,
			"desc": "Одолейте %s Lv. %d на острове «%s»." % [bn, blv, String(island.get("name", ""))],
			"target_kinds": b_kinds,
			"count": bc,
			"level": blv,
			"xp_reward": int(bxp * 1.45) + 80,
			"coin_reward": bcoins + 80
		})
	return offers


static func island_by_id(island_id: String) -> Dictionary:
	if not _islands_cache_ready:
		islands()
	return _islands_by_id.get(island_id, {}) as Dictionary


static func islands() -> Array[Dictionary]:
	if _islands_cache_ready:
		return _islands_cache
	var out: Array[Dictionary] = []
	for raw in _compact_islands():
		out.append(_expand_island(raw as Dictionary))
	_islands_cache = out
	_islands_by_id.clear()
	for isl in out:
		_islands_by_id[String(isl.get("id", ""))] = isl
	_compass_cache.clear()
	_islands_cache_ready = true
	return out


static func _compact_islands() -> Array[Dictionary]:
	var list: Array[Dictionary] = []

	list.append({
		"id": "start", "name": "Стартовый остров", "level_min": 1, "level_max": 15,
		"pos": Vector2(-2600, 1400), "radius": 470.0, "biome": "meadow", "seed": 11.3,
		"ground": Color("#79C97D"), "ground_dark": Color("#5DAE68"), "ground_light": Color("#9AD99A"),
		"sand": Color("#F4DFA8"), "sand_dark": Color("#DFC58C"), "accent": Color("#0B67A3"),
		"roof": Color("#C95B4A"), "dock_dir": Vector2(1.0, 0.22),
		"buildings": [
			{"type": "house", "pos": Vector2(-170, -120), "size": Vector2(150, 105), "roof": Color("#C95B4A")},
			{"type": "tavern", "pos": Vector2(125, -160), "size": Vector2(190, 125), "roof": Color("#D9824D")},
			{"type": "tower", "pos": Vector2(-25, 175), "size": Vector2(95, 120), "roof": Color("#5A7FA5")}
		],
		"props": [
			{"type": "palm", "pos": Vector2(-330, 60), "scale": 1.05},
			{"type": "palm", "pos": Vector2(290, 120), "scale": 0.95},
			{"type": "palm", "pos": Vector2(20, -260), "scale": 1.0},
			{"type": "rock", "pos": Vector2(-250, 220), "scale": 0.9},
			{"type": "rock", "pos": Vector2(230, 240), "scale": 0.75}
		],
		"npcs": [
			{"id": "boat_start", "name": "Торговец лодок", "role": "boat", "pos": Vector2(350, 250)},
			{"id": "quest_start", "name": "Смотритель острова", "role": "quest", "pos": Vector2(55, -40)},
			{"id": "sword_dealer_start", "name": "Дилер мечей", "role": "sword_dealer", "pos": Vector2(-170, 70)},
			{"id": "recruiter_start", "name": "Вербовщик флота", "role": "recruiter", "pos": Vector2(190, 60)}
		],
		"enemies": [
			{"kind": "battle_cat", "name": "Боевой кот", "level": 5, "count": 3}
		],
		"bosses": [
			{"kind": "cat_boss", "name": "Кот-главарь", "level": 10, "count": 1}
		],
		"quest": {"title": "Кошачья тропа", "desc": "Разгоните боевых котов Lv. 5 и одолейте Кота-главаря Lv. 10 на стартовом острове."}
	})

	list.append({
		"id": "monkey", "name": "Остров обезьян · Джунгли", "level_min": 15, "level_max": 30,
		"pos": Vector2(-700, 2300), "radius": 440.0, "biome": "jungle", "seed": 23.7,
		"ground": Color("#3F9E5B"), "ground_dark": Color("#2A7B48"), "ground_light": Color("#69B96E"),
		"sand": Color("#DCCB8C"), "sand_dark": Color("#C4AF70"), "accent": Color("#F2A93B"),
		"roof": Color("#B5652D"), "dock_dir": Vector2(-0.15, -1.0),
		"buildings": [
			{"type": "gazebo", "pos": Vector2(0, -20), "size": Vector2(250, 165), "roof": Color("#B5652D")},
			{"type": "hut", "pos": Vector2(-205, 120), "size": Vector2(130, 95), "roof": Color("#8B5A2B")},
			{"type": "totem", "pos": Vector2(195, 120), "size": Vector2(80, 120), "roof": Color("#E08B2E")}
		],
		"props": [
			{"type": "palm", "pos": Vector2(-330, -80), "scale": 1.2},
			{"type": "palm", "pos": Vector2(300, -130), "scale": 1.15},
			{"type": "palm", "pos": Vector2(-270, 250), "scale": 1.0},
			{"type": "palm", "pos": Vector2(280, 230), "scale": 1.05},
			{"type": "palm", "pos": Vector2(-80, 285), "scale": 0.95},
			{"type": "rock", "pos": Vector2(320, 40), "scale": 0.8},
			{"type": "column", "pos": Vector2(-325, 130), "scale": 1.0}
		],
		"npcs": [
			{"id": "boat_monkey", "name": "Торговец лодок", "role": "boat", "pos": Vector2(-340, 300)},
			{"id": "quest_monkey", "name": "Смотритель джунглей", "role": "quest", "pos": Vector2(-55, 35)},
			{"id": "spinner_monkey", "name": "Крутильщик плодов", "role": "fruit_spinner", "pos": Vector2(0, -15)}
		],
		"enemies": [
			{"kind": "monkey", "name": "Обезьяна", "level": 14, "count": 4},
			{"kind": "gorilla", "name": "Горилла", "level": 20, "count": 3}
		],
		"bosses": [
			{"kind": "gorilla_king", "name": "Король Горилл", "level": 25, "count": 1}
		],
		"quest": {"title": "Джунгли шумят", "desc": "Проверьте беседку Крутильщика плодов и одолейте Короля Горилл в глубине джунглей."}
	})

	list.append({
		"id": "pirate", "name": "Остров пиратов", "level_min": 30, "level_max": 60,
		"pos": Vector2(1100, 2000), "radius": 460.0, "biome": "pirate", "seed": 31.1,
		"ground": Color("#A88B6A"), "ground_dark": Color("#7E654B"), "ground_light": Color("#C4A780"),
		"sand": Color("#E7CF9D"), "sand_dark": Color("#CEB27D"), "accent": Color("#C94C4C"),
		"roof": Color("#5D3A32"), "dock_dir": Vector2(0.85, -0.55),
		"buildings": [
			{"type": "tavern", "pos": Vector2(-170, -130), "size": Vector2(205, 130), "roof": Color("#6D3F35")},
			{"type": "house", "pos": Vector2(140, -145), "size": Vector2(150, 105), "roof": Color("#8A4B38")},
			{"type": "tower", "pos": Vector2(-15, 170), "size": Vector2(105, 140), "roof": Color("#4A3A45")}
		],
		"props": [
			{"type": "palm", "pos": Vector2(-320, 75), "scale": 1.1},
			{"type": "palm", "pos": Vector2(300, 125), "scale": 1.0},
			{"type": "rock", "pos": Vector2(-260, 230), "scale": 1.0},
			{"type": "rock", "pos": Vector2(260, 260), "scale": 0.9},
			{"type": "column", "pos": Vector2(315, -40), "scale": 1.0}
		],
		"npcs": [
			{"id": "boat_pirate", "name": "Торговец лодок", "role": "boat", "pos": Vector2(365, 235)},
			{"id": "quest_pirate", "name": "Боцман", "role": "quest", "pos": Vector2(0, 25)},
			{"id": "sword_dealer_pirate", "name": "Дилер мечей", "role": "sword_dealer", "pos": Vector2(-185, 65)}
		],
		"enemies": [
			{"kind": "pirate", "name": "Пират", "level": 35, "count": 4},
			{"kind": "brute", "name": "Громила", "level": 45, "count": 3}
		],
		"bosses": [
			{"kind": "blade_captain", "name": "Капитан-клинков", "level": 55, "count": 1}
		],
		"quest": {"title": "Чёрные паруса", "desc": "Разбейте пиратский отряд и бросьте вызов Капитану-клинков на восточном причале."}
	})

	list.append({
		"id": "desert", "name": "Пустынный остров", "level_min": 60, "level_max": 90,
		"pos": Vector2(2900, 1100), "radius": 470.0, "biome": "desert", "seed": 41.4,
		"ground": Color("#E1B86A"), "ground_dark": Color("#C4944C"), "ground_light": Color("#F0D08B"),
		"sand": Color("#F7D58A"), "sand_dark": Color("#DFB86C"), "accent": Color("#E58A2E"),
		"roof": Color("#B56E35"), "dock_dir": Vector2(-0.55, -0.85),
		"buildings": [
			{"type": "temple", "pos": Vector2(0, -115), "size": Vector2(210, 140), "roof": Color("#C78A45")},
			{"type": "house", "pos": Vector2(-205, 130), "size": Vector2(140, 100), "roof": Color("#AE6B39")},
			{"type": "market", "pos": Vector2(200, 125), "size": Vector2(155, 110), "roof": Color("#D59A4D")}
		],
		"props": [
			{"type": "palm", "pos": Vector2(-335, -20), "scale": 1.05},
			{"type": "palm", "pos": Vector2(325, -10), "scale": 1.0},
			{"type": "column", "pos": Vector2(-290, 245), "scale": 1.15},
			{"type": "column", "pos": Vector2(-210, 280), "scale": 1.1},
			{"type": "rock", "pos": Vector2(290, 250), "scale": 1.0},
			{"type": "rock", "pos": Vector2(90, 290), "scale": 0.8}
		],
		"npcs": [
			{"id": "boat_desert", "name": "Торговец лодок", "role": "boat", "pos": Vector2(-80, 380)},
			{"id": "quest_desert", "name": "Караванщик", "role": "quest", "pos": Vector2(20, 30)},
			{"id": "sword_dealer_desert", "name": "Дилер мечей", "role": "sword_dealer", "pos": Vector2(-170, -20)}
		],
		"enemies": [
			{"kind": "desert_bandit", "name": "Пустынный бандит", "level": 60, "count": 4},
			{"kind": "desert_officer", "name": "Офицер пустыни", "level": 70, "count": 3}
		],
		"bosses": [],
		"quest": {"title": "Песчаный след", "desc": "Очистите караванный путь от пустынных бандитов и их офицеров."}
	})

	list.append({
		"id": "winter", "name": "Зимний остров", "level_min": 90, "level_max": 120,
		"pos": Vector2(3600, -500), "radius": 455.0, "biome": "winter", "seed": 53.8,
		"ground": Color("#DDEAF3"), "ground_dark": Color("#B8D1E3"), "ground_light": Color("#F4FAFF"),
		"sand": Color("#C5DDEB"), "sand_dark": Color("#ACC9DB"), "accent": Color("#5BA9D6"),
		"roof": Color("#597A96"), "dock_dir": Vector2(-0.9, 0.4),
		"buildings": [
			{"type": "ice_keep", "pos": Vector2(-150, -135), "size": Vector2(190, 135), "roof": Color("#6B8FA9")},
			{"type": "house", "pos": Vector2(160, -140), "size": Vector2(150, 105), "roof": Color("#7C9BB2")},
			{"type": "temple", "pos": Vector2(10, 155), "size": Vector2(180, 125), "roof": Color("#5E87A8")}
		],
		"props": [
			{"type": "pine", "pos": Vector2(-320, 40), "scale": 1.15},
			{"type": "pine", "pos": Vector2(315, 70), "scale": 1.1},
			{"type": "pine", "pos": Vector2(-250, 265), "scale": 1.0},
			{"type": "pine", "pos": Vector2(260, 255), "scale": 0.95},
			{"type": "rock", "pos": Vector2(-40, 295), "scale": 1.0},
			{"type": "column", "pos": Vector2(-305, -150), "scale": 1.0}
		],
		"npcs": [
			{"id": "boat_winter", "name": "Торговец лодок", "role": "boat", "pos": Vector2(-350, 170)},
			{"id": "quest_winter", "name": "Хранитель льдов", "role": "quest", "pos": Vector2(-10, -35)},
			{"id": "teacher_winter", "name": "Учитель техник", "role": "technique_teacher", "pos": Vector2(35, 50)},
			{"id": "sword_dealer_winter", "name": "Дилер мечей", "role": "sword_dealer", "pos": Vector2(165, 20)}
		],
		"enemies": [
			{"kind": "snow_bandit", "name": "Снежный бандит", "level": 90, "count": 4},
			{"kind": "snowman", "name": "Снеговик", "level": 100, "count": 3}
		],
		"bosses": [
			{"kind": "yeti", "name": "Йети", "level": 105, "count": 1}
		],
		"quest": {"title": "Ледяная тропа", "desc": "Найдите Учителя техник у храма и одолейте Йети в снежных сугробах."}
	})

	list.append({
		"id": "central", "name": "Центральный город", "level_min": 100, "level_max": 700,
		"pos": Vector2(0, 0), "radius": 610.0, "biome": "city", "seed": 67.2,
		"ground": Color("#A9C5D8"), "ground_dark": Color("#8DAFC6"), "ground_light": Color("#C9DEEE"),
		"sand": Color("#D8E8F4"), "sand_dark": Color("#BFD5E5"), "accent": Color("#0B67A3"),
		"roof": Color("#2E6E9E"), "dock_dir": Vector2(0.0, 1.0),
		"buildings": [
			{"type": "palace", "pos": Vector2(0, -190), "size": Vector2(270, 160), "roof": Color("#2E6E9E")},
			{"type": "shop", "pos": Vector2(-250, 40), "size": Vector2(155, 110), "roof": Color("#C95B4A")},
			{"type": "shop", "pos": Vector2(250, 40), "size": Vector2(155, 110), "roof": Color("#4D9A6A")},
			{"type": "fountain", "pos": Vector2(0, 20), "size": Vector2(140, 140), "roof": Color("#8CCBFF")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-360, -100), "scale": 1.35},
			{"type": "column", "pos": Vector2(360, -100), "scale": 1.35},
			{"type": "column", "pos": Vector2(-365, 165), "scale": 1.35},
			{"type": "column", "pos": Vector2(365, 165), "scale": 1.35},
			{"type": "palm", "pos": Vector2(-185, 310), "scale": 1.15},
			{"type": "palm", "pos": Vector2(185, 310), "scale": 1.15}
		],
		"npcs": [
			{"id": "boat_central", "name": "Торговец лодок", "role": "boat", "pos": Vector2(0, 560)},
			{"id": "quest_central", "name": "Глава города", "role": "quest", "pos": Vector2(80, -90)},
			{"id": "home_central", "name": "Home Point", "role": "home_point", "pos": Vector2(0, 135)},
			{"id": "weapon_central", "name": "Торговец оружием", "role": "weapon_merchant", "pos": Vector2(-245, 50)},
			{"id": "fruit_central", "name": "Торговец плодами", "role": "fruit_merchant", "pos": Vector2(245, 50)},
			{"id": "sword_dealer_central", "name": "Дилер мечей", "role": "sword_dealer", "pos": Vector2(-160, -25)}
		],
		"enemies": [],
		"bosses": [
			{"kind": "sawyer", "name": "Пильщик", "level": 100, "count": 1}
		],
		"quest": {"title": "Сердце Первого моря", "desc": "Активируйте Home Point, посетите торговцев и победите Пильщика на площади."}
	})

	list.append({
		"id": "fortress", "name": "Крепость Дозора", "level_min": 120, "level_max": 150,
		"pos": Vector2(2300, -2000), "radius": 475.0, "biome": "fortress", "seed": 71.9,
		"ground": Color("#7A8794"), "ground_dark": Color("#5B6672"), "ground_light": Color("#9BA8B4"),
		"sand": Color("#B4C0C9"), "sand_dark": Color("#9CA8B3"), "accent": Color("#385E82"),
		"roof": Color("#2F4B66"), "dock_dir": Vector2(-0.3, 0.95),
		"buildings": [
			{"type": "fortress", "pos": Vector2(0, -130), "size": Vector2(260, 155), "roof": Color("#344F6A")},
			{"type": "tower", "pos": Vector2(-215, 125), "size": Vector2(105, 145), "roof": Color("#3A5876")},
			{"type": "barracks", "pos": Vector2(215, 125), "size": Vector2(170, 115), "roof": Color("#445E78")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-350, 40), "scale": 1.25},
			{"type": "column", "pos": Vector2(350, 40), "scale": 1.25},
			{"type": "rock", "pos": Vector2(-280, 270), "scale": 1.0},
			{"type": "rock", "pos": Vector2(285, 270), "scale": 0.95},
			{"type": "pine", "pos": Vector2(-100, 300), "scale": 0.95}
		],
		"npcs": [
			{"id": "boat_fortress", "name": "Торговец лодок", "role": "boat", "pos": Vector2(-40, 390)},
			{"id": "quest_fortress", "name": "Дежурный офицер", "role": "quest", "pos": Vector2(-75, 10)}
		],
		"enemies": [
			{"kind": "watch_elder", "name": "Старшина", "level": 130, "count": 4}
		],
		"bosses": [
			{"kind": "vice_admiral", "name": "Вице-адмирал", "level": 140, "count": 1},
			{"kind": "greybeard", "name": "Седобородый", "level": 150, "count": 1}
		],
		"quest": {"title": "Устав Дозора", "desc": "Старшины крепости не пропустят дальше без боя: одолейте Вице-адмирала и Седобородого."}
	})

	list.append({
		"id": "lower_sky", "name": "Нижние Небесные острова", "level_min": 150, "level_max": 190,
		"pos": Vector2(-100, -2800), "radius": 435.0, "biome": "sky_lower", "seed": 83.6,
		"ground": Color("#8FD0C7"), "ground_dark": Color("#68B3AA"), "ground_light": Color("#B4E3DC"),
		"sand": Color("#D8F3EF"), "sand_dark": Color("#B8DFDA"), "accent": Color("#7D6BD6"),
		"roof": Color("#5B4BA8"), "dock_dir": Vector2(0.25, 1.0),
		"buildings": [
			{"type": "sky_pavilion", "pos": Vector2(-130, -115), "size": Vector2(190, 135), "roof": Color("#7261C4")},
			{"type": "shrine", "pos": Vector2(150, -105), "size": Vector2(140, 120), "roof": Color("#8876D8")},
			{"type": "tower", "pos": Vector2(10, 145), "size": Vector2(100, 135), "roof": Color("#6757B8")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-305, 70), "scale": 1.2},
			{"type": "column", "pos": Vector2(310, 60), "scale": 1.2},
			{"type": "rock", "pos": Vector2(-250, 260), "scale": 0.95},
			{"type": "rock", "pos": Vector2(245, 255), "scale": 0.9},
			{"type": "palm", "pos": Vector2(-320, -145), "scale": 1.0}
		],
		"npcs": [
			{"id": "boat_lower_sky", "name": "Торговец лодок", "role": "boat", "pos": Vector2(35, 365)},
			{"id": "quest_lower_sky", "name": "Небесный проводник", "role": "quest", "pos": Vector2(15, 15)}
		],
		"enemies": [
			{"kind": "sky_bandit", "name": "Небесный бандит", "level": 160, "count": 4},
			{"kind": "dark_master", "name": "Тёмный мастер", "level": 180, "count": 3}
		],
		"bosses": [],
		"quest": {"title": "Тропа облаков", "desc": "Расчистите нижние небесные острова от бандитов и Тёмных мастеров."}
	})

	list.append({
		"id": "prison", "name": "Тюрьма", "level_min": 190, "level_max": 250,
		"pos": Vector2(-2100, -2500), "radius": 430.0, "biome": "prison", "seed": 91.2,
		"ground": Color("#6B7178"), "ground_dark": Color("#4C525A"), "ground_light": Color("#8B929B"),
		"sand": Color("#A8AFB8"), "sand_dark": Color("#8F96A0"), "accent": Color("#8A3B3B"),
		"roof": Color("#3E4349"), "dock_dir": Vector2(0.85, 0.55),
		"buildings": [
			{"type": "prison", "pos": Vector2(0, -125), "size": Vector2(250, 150), "roof": Color("#42484F")},
			{"type": "watchtower", "pos": Vector2(-195, 135), "size": Vector2(95, 140), "roof": Color("#353B41")},
			{"type": "watchtower", "pos": Vector2(195, 135), "size": Vector2(95, 140), "roof": Color("#353B41")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-310, -20), "scale": 1.2},
			{"type": "column", "pos": Vector2(315, -20), "scale": 1.2},
			{"type": "rock", "pos": Vector2(-240, 265), "scale": 0.95},
			{"type": "rock", "pos": Vector2(250, 265), "scale": 0.95}
		],
		"npcs": [
			{"id": "boat_prison", "name": "Торговец лодок", "role": "boat", "pos": Vector2(325, 220)},
			{"id": "quest_prison", "name": "Надзиратель-секретарь", "role": "quest", "pos": Vector2(0, 20)}
		],
		"enemies": [
			{"kind": "prisoner", "name": "Заключённый", "level": 200, "count": 4},
			{"kind": "danger_prisoner", "name": "Опасный заключённый", "level": 220, "count": 3}
		],
		"bosses": [
			{"kind": "warden", "name": "Надзиратель", "level": 230, "count": 1},
			{"kind": "chief_warden", "name": "Главный надзиратель", "level": 240, "count": 1},
			{"kind": "swan", "name": "Лебедь", "level": 250, "count": 1}
		],
		"quest": {"title": "Тишина блоков", "desc": "Пробейтесь через заключённых и одолейте Надзирателя, Главного надзирателя и Лебедя."}
	})

	list.append({
		"id": "colosseum", "name": "Колизей", "level_min": 225, "level_max": 240,
		"pos": Vector2(-3700, -900), "radius": 450.0, "biome": "colosseum", "seed": 101.5,
		"ground": Color("#C9A57A"), "ground_dark": Color("#A8835B"), "ground_light": Color("#E2C39B"),
		"sand": Color("#F0D9B5"), "sand_dark": Color("#D8BD95"), "accent": Color("#C25B3A"),
		"roof": Color("#8A3E2D"), "dock_dir": Vector2(1.0, 0.1),
		"buildings": [
			{"type": "arena", "pos": Vector2(0, -90), "size": Vector2(310, 205), "roof": Color("#9A4A34")},
			{"type": "barracks", "pos": Vector2(-220, 170), "size": Vector2(155, 110), "roof": Color("#A65B3F")},
			{"type": "shop", "pos": Vector2(220, 165), "size": Vector2(145, 105), "roof": Color("#B56342")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-335, 55), "scale": 1.3},
			{"type": "column", "pos": Vector2(335, 55), "scale": 1.3},
			{"type": "column", "pos": Vector2(-300, -205), "scale": 1.2},
			{"type": "column", "pos": Vector2(300, -205), "scale": 1.2},
			{"type": "rock", "pos": Vector2(30, 300), "scale": 0.9}
		],
		"npcs": [
			{"id": "boat_colosseum", "name": "Торговец лодок", "role": "boat", "pos": Vector2(390, 60)},
			{"id": "quest_colosseum", "name": "Распорядитель арены", "role": "arena", "pos": Vector2(0, 85)}
		],
		"enemies": [
			{"kind": "gladiator", "name": "Гладиатор", "level": 232, "count": 5}
		],
		"bosses": [],
		"quest": {"title": "Арена Колизея", "desc": "Квест распорядителя: победите пять гладиаторов на арене и вернитесь за наградой."}
	})

	list.append({
		"id": "volcanic", "name": "Вулканическая деревня", "level_min": 240, "level_max": 375,
		"pos": Vector2(-3800, 600), "radius": 485.0, "biome": "volcanic", "seed": 113.9,
		"ground": Color("#4A3431"), "ground_dark": Color("#2F2322"), "ground_light": Color("#6B4C46"),
		"sand": Color("#5C4842"), "sand_dark": Color("#463531"), "accent": Color("#F0642D"),
		"roof": Color("#7A2F1E"), "dock_dir": Vector2(-0.4, -0.9),
		"buildings": [
			{"type": "forge", "pos": Vector2(-150, -130), "size": Vector2(185, 125), "roof": Color("#8A3B24")},
			{"type": "house", "pos": Vector2(155, -135), "size": Vector2(145, 100), "roof": Color("#6A2E22")},
			{"type": "tower", "pos": Vector2(5, 175), "size": Vector2(105, 145), "roof": Color("#5C2C26")}
		],
		"props": [
			{"type": "volcano", "pos": Vector2(-20, -245), "scale": 1.25},
			{"type": "rock", "pos": Vector2(-310, 75), "scale": 1.15},
			{"type": "rock", "pos": Vector2(310, 95), "scale": 1.05},
			{"type": "column", "pos": Vector2(-330, 245), "scale": 1.2},
			{"type": "column", "pos": Vector2(330, 240), "scale": 1.2}
		],
		"npcs": [
			{"id": "boat_volcanic", "name": "Торговец лодок", "role": "boat", "pos": Vector2(-140, 395)},
			{"id": "quest_volcanic", "name": "Старейшина вулкана", "role": "quest", "pos": Vector2(20, 25)}
		],
		"enemies": [
			{"kind": "lava_fighter", "name": "Лавовый боец", "level": 300, "count": 5}
		],
		"bosses": [
			{"kind": "magma_admiral", "name": "Магмовый адмирал", "level": 350, "count": 1}
		],
		"quest": {"title": "Жар под ногами", "desc": "Лавовые бойцы деревни ждут достойного соперника, а Магмовый адмирал — у кратера."}
	})

	list.append({
		"id": "underwater", "name": "Подводный город", "level_min": 375, "level_max": 425,
		"pos": Vector2(-3300, 2200), "radius": 475.0, "biome": "underwater", "seed": 127.4,
		"ground": Color("#2D7F9D"), "ground_dark": Color("#1F617D"), "ground_light": Color("#4AA6C4"),
		"sand": Color("#77C7D6"), "sand_dark": Color("#5CAEBF"), "accent": Color("#F26D85"),
		"roof": Color("#2E5E8A"), "dock_dir": Vector2(0.7, -0.6),
		"buildings": [
			{"type": "dome", "pos": Vector2(0, -115), "size": Vector2(245, 170), "roof": Color("#3D86B5")},
			{"type": "palace", "pos": Vector2(-205, 135), "size": Vector2(175, 120), "roof": Color("#346F9E")},
			{"type": "shrine", "pos": Vector2(205, 130), "size": Vector2(145, 120), "roof": Color("#4A97C4")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-330, -30), "scale": 1.25},
			{"type": "column", "pos": Vector2(330, -30), "scale": 1.25},
			{"type": "rock", "pos": Vector2(-270, 270), "scale": 1.05},
			{"type": "rock", "pos": Vector2(270, 270), "scale": 1.0},
			{"type": "coral", "pos": Vector2(105, 275), "scale": 1.1},
			{"type": "coral", "pos": Vector2(-100, 280), "scale": 1.0}
		],
		"npcs": [
			{"id": "boat_underwater", "name": "Торговец лодок", "role": "boat", "pos": Vector2(320, 255)},
			{"id": "quest_underwater", "name": "Хранитель рифа", "role": "quest", "pos": Vector2(10, 20)},
			{"id": "sword_dealer_underwater", "name": "Дилер мечей", "role": "sword_dealer", "pos": Vector2(-170, 10)}
		],
		"enemies": [
			{"kind": "reef_warrior", "name": "Рифовый воин", "level": 400, "count": 5}
		],
		"bosses": [
			{"kind": "depth_lord", "name": "Владыка глубин", "level": 425, "count": 1}
		],
		"quest": {"title": "Шёпот глубин", "desc": "Рифовые воины охраняют купола, а Владыка глубин ждёт в центральном дворце."}
	})

	list.append({
		"id": "upper_sky", "name": "Верхние Небесные острова", "level_min": 425, "level_max": 500,
		"pos": Vector2(0, -4400), "radius": 425.0, "biome": "sky_upper", "seed": 139.6,
		"ground": Color("#B58AE0"), "ground_dark": Color("#8D63BC"), "ground_light": Color("#D2B3F2"),
		"sand": Color("#E6D5FF"), "sand_dark": Color("#CBB5E8"), "accent": Color("#F2C14E"),
		"roof": Color("#6A4BA8"), "dock_dir": Vector2(0.85, 0.4),
		"buildings": [
			{"type": "sky_pavilion", "pos": Vector2(-135, -120), "size": Vector2(195, 135), "roof": Color("#7756B8")},
			{"type": "palace", "pos": Vector2(155, -115), "size": Vector2(185, 130), "roof": Color("#62459E")},
			{"type": "temple", "pos": Vector2(0, 150), "size": Vector2(175, 125), "roof": Color("#8060C4")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-305, 75), "scale": 1.3},
			{"type": "column", "pos": Vector2(305, 75), "scale": 1.3},
			{"type": "rock", "pos": Vector2(-240, 265), "scale": 0.95},
			{"type": "rock", "pos": Vector2(250, 260), "scale": 0.95},
			{"type": "column", "pos": Vector2(-320, -145), "scale": 1.15}
		],
		"npcs": [
			{"id": "boat_upper_sky", "name": "Торговец лодок", "role": "boat", "pos": Vector2(230, 345)},
			{"id": "quest_upper_sky", "name": "Хранитель грома", "role": "quest", "pos": Vector2(10, 25)}
		],
		"enemies": [
			{"kind": "sky_archer", "name": "Небесный стрелок", "level": 455, "count": 4},
			{"kind": "thunder_priest", "name": "Жрец грома", "level": 480, "count": 3}
		],
		"bosses": [
			{"kind": "thunderer", "name": "Громовержец", "level": 575, "count": 1}
		],
		"quest": {"title": "Выше облаков", "desc": "Верхние острова полны грома: одолейте Громовержца Lv. 575."}
	})

	list.append({
		"id": "fountain", "name": "Город фонтанов", "level_min": 500, "level_max": 700,
		"pos": Vector2(1900, -4300), "radius": 505.0, "biome": "fountain", "seed": 149.8,
		"ground": Color("#8BCFE0"), "ground_dark": Color("#66B1C8"), "ground_light": Color("#B7E6F1"),
		"sand": Color("#EAF7FF"), "sand_dark": Color("#CBE7F2"), "accent": Color("#2C9FC7"),
		"roof": Color("#2D7DA3"), "dock_dir": Vector2(-0.85, 0.5),
		"buildings": [
			{"type": "fountain", "pos": Vector2(0, 10), "size": Vector2(180, 180), "roof": Color("#8CCBFF")},
			{"type": "palace", "pos": Vector2(0, -185), "size": Vector2(250, 150), "roof": Color("#2D7DA3")},
			{"type": "shop", "pos": Vector2(-235, 80), "size": Vector2(150, 110), "roof": Color("#4AA1B8")},
			{"type": "temple", "pos": Vector2(235, 85), "size": Vector2(165, 120), "roof": Color("#3A8FAE")}
		],
		"props": [
			{"type": "column", "pos": Vector2(-380, -95), "scale": 1.4},
			{"type": "column", "pos": Vector2(380, -95), "scale": 1.4},
			{"type": "column", "pos": Vector2(-375, 245), "scale": 1.35},
			{"type": "column", "pos": Vector2(375, 245), "scale": 1.35},
			{"type": "palm", "pos": Vector2(-260, 315), "scale": 1.15},
			{"type": "palm", "pos": Vector2(265, 315), "scale": 1.1}
		],
		"npcs": [
			{"id": "boat_fountain", "name": "Торговец лодок", "role": "boat", "pos": Vector2(-320, 330)},
			{"id": "quest_fountain", "name": "Смотритель фонтанов", "role": "quest", "pos": Vector2(-20, 150)},
			{"id": "sword_dealer_fountain", "name": "Дилер мечей", "role": "sword_dealer", "pos": Vector2(-170, -30)}
		],
		"enemies": [
			{"kind": "fountain_guard", "name": "Страж фонтанов", "level": 550, "count": 4},
			{"kind": "hydro_mage", "name": "Гидромаг", "level": 620, "count": 3}
		],
		"bosses": [
			{"kind": "cyborg", "name": "Киборг", "level": 675, "count": 1}
		],
		"quest": {"title": "Последний фонтан", "desc": "Город фонтанов хранит сильнейшего противника Первого моря — Киборга Lv. 700."}
	})

	return list


# ---------------------------------------------------------------------------
# Масштабирование мира (острова x4), зонирование и статичный декор
# ---------------------------------------------------------------------------

static func prop_radius(kind: String) -> float:
	match kind:
		"palm":
			return 11.0
		"pine":
			return 13.0
		"rock":
			return 26.0
		"column":
			return 15.0
		"volcano":
			return 52.0
		"coral":
			return 15.0
		"snowdrift":
			return 22.0
		_:
			return 0.0


## Коллизии построек и декора в локальных координатах острова.
static func blocked_local(local: Vector2, island: Dictionary) -> bool:
	var buildings: Array = island.get("buildings", []) as Array
	for bd in buildings:
		var b: Dictionary = bd as Dictionary
		var t: String = String(b.get("type", ""))
		if t == "gazebo":
			continue
		var bp: Vector2 = b.get("pos", Vector2.ZERO) as Vector2
		var bs: Vector2 = b.get("size", Vector2(120, 90)) as Vector2
		if t == "fountain":
			if local.distance_to(bp) < bs.x * 0.44:
				return true
		else:
			if absf(local.x - bp.x) < bs.x * 0.5 - 6.0 and absf(local.y - bp.y) < bs.y * 0.5 - 2.0:
				return true
	var props: Array = island.get("props", []) as Array
	for pd in props:
		var pr: Dictionary = pd as Dictionary
		var rad: float = prop_radius(String(pr.get("type", ""))) * float(pr.get("scale", 1.0))
		if rad <= 0.0:
			continue
		var pp: Vector2 = pr.get("pos", Vector2.ZERO) as Vector2
		if local.distance_to(pp) < rad:
			return true
	return false


## Локальная точка врага: поляна своего типа или место на арене босса.
static func enemy_local_pos(island: Dictionary, kind: String, index: int, boss: bool) -> Vector2:
	if boss:
		var spots: Dictionary = island.get("boss_spots", {}) as Dictionary
		var key: String = kind if index == 0 else "%s#%d" % [kind, index]
		if spots.has(key):
			return spots[key] as Vector2
		var ba: Dictionary = island.get("boss_arena", {}) as Dictionary
		return ba.get("pos", Vector2.ZERO) as Vector2
	var glades: Array = island.get("enemy_glades", []) as Array
	for gd in glades:
		var g: Dictionary = gd as Dictionary
		if String(g.get("kind", "")) != kind:
			continue
		var gc: Vector2 = g.get("pos", Vector2.ZERO) as Vector2
		var n: int = int(g.get("count", 1))
		if n <= 1:
			return gc
		var ring_r: float = maxf(95.0, float(n) * 30.0 + 15.0)
		var ang0: float = float(abs(kind.hash()) % 360) * PI / 180.0
		var ang: float = ang0 + TAU * float(index) / float(n)
		return gc + Vector2(cos(ang), sin(ang)) * ring_r
	return Vector2.ZERO


static func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _expand_island(raw: Dictionary) -> Dictionary:
	var isl: Dictionary = raw.duplicate(true)
	var center: Vector2 = raw.get("pos", Vector2.ZERO) as Vector2
	isl["pos"] = center * WORLD_SCALE
	var r: float = clampf(float(raw.get("radius", 450.0)) * WORLD_SCALE, ISLAND_RADIUS_MIN, ISLAND_RADIUS_MAX)
	isl["radius"] = r
	var seed_v: float = float(isl.get("seed", 1.0))
	var dir: Vector2 = dock_direction(isl)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var dock_angle: float = dir.angle()
	var dock_start_l: Vector2 = dir * r * 0.80
	var dock_end_l: Vector2 = dir * (r + 155.0)

	# Постройки: пропорционально увеличиваем позиции и размеры.
	var new_buildings: Array = []
	for bd in (isl.get("buildings", []) as Array):
		var b: Dictionary = (bd as Dictionary).duplicate(true)
		b["pos"] = (b.get("pos", Vector2.ZERO) as Vector2) * LAYOUT_SCALE
		b["size"] = (b.get("size", Vector2(120, 90)) as Vector2) * LAYOUT_SCALE
		new_buildings.append(b)
	isl["buildings"] = new_buildings

	# NPC: торговец лодок у причала, остальные — в мирной площади (хабе).
	var new_npcs: Array = []
	for nd in (isl.get("npcs", []) as Array):
		var n: Dictionary = (nd as Dictionary).duplicate(true)
		var role: String = String(n.get("role", ""))
		if role == "boat":
			n["pos"] = dir * (r * 0.80 - 24.0) + perp * 78.0
		else:
			n["pos"] = (n.get("pos", Vector2.ZERO) as Vector2) * NPC_LAYOUT_SCALE
		new_npcs.append(n)
	isl["npcs"] = new_npcs

	# Базовые декорации.
	var base_props: Array = []
	for pd in (isl.get("props", []) as Array):
		var pr: Dictionary = (pd as Dictionary).duplicate(true)
		pr["pos"] = (pr.get("pos", Vector2.ZERO) as Vector2) * PROP_LAYOUT_SCALE
		pr["scale"] = float(pr.get("scale", 1.0)) * 1.45
		base_props.append(pr)
	isl["props"] = base_props

	# Мирные зоны: причал с торговцем лодок (safe_radius >= 440), хаб (>= 500), гача.
	var safe_zones: Array = []
	var dock_len: float = dock_start_l.distance_to(dock_end_l)
	safe_zones.append({
		"pos": (dock_start_l + dock_end_l) * 0.5,
		"radius": dock_len * 0.5 + DOCK_ZONE_PAD,
		"kind": "dock"
	})
	safe_zones.append({"pos": Vector2.ZERO, "radius": HUB_RADIUS, "kind": "hub"})
	for bd2 in new_buildings:
		var b2: Dictionary = bd2 as Dictionary
		if String(b2.get("type", "")) == "gazebo":
			safe_zones.append({"pos": b2.get("pos", Vector2.ZERO) as Vector2, "radius": 340.0, "kind": "gacha"})
	for nd2 in new_npcs:
		var n2: Dictionary = nd2 as Dictionary
		if String(n2.get("role", "")) == "fruit_spinner":
			safe_zones.append({"pos": n2.get("pos", Vector2.ZERO) as Vector2, "radius": 240.0, "kind": "gacha"})
	isl["safe_zones"] = safe_zones
	isl["hub_radius"] = HUB_RADIUS

	# Боевые поляны по типам врагов: разнесены по сторонам от причала.
	var enemies_raw: Array = isl.get("enemies", []) as Array
	var glades: Array = []
	var glade_angles: Array[float] = []
	if enemies_raw.size() == 1:
		glade_angles.append(dock_angle + 2.3)
	elif enemies_raw.size() >= 2:
		glade_angles.append(dock_angle + 2.0)
		glade_angles.append(dock_angle - 2.0)
		glade_angles.append(dock_angle + 2.65)
		glade_angles.append(dock_angle - 2.65)
	for i in range(enemies_raw.size()):
		var ed: Dictionary = enemies_raw[i] as Dictionary
		var ang: float = glade_angles[i % glade_angles.size()]
		var gp: Vector2 = Vector2(cos(ang), sin(ang)) * (r * GLADE_DIST_FACTOR)
		glades.append({
			"kind": String(ed.get("kind", "enemy")),
			"name": String(ed.get("name", "Враг")),
			"level": int(ed.get("level", 5)),
			"count": int(ed.get("count", 1)),
			"pos": gp,
			"radius": GLADE_RADIUS
		})
	isl["enemy_glades"] = glades

	# Арена босса в дальней части острова, напротив причала.
	var bosses_raw: Array = isl.get("bosses", []) as Array
	var boss_arena: Dictionary = {}
	var boss_spots: Dictionary = {}
	if not bosses_raw.is_empty():
		var bc: Vector2 = Vector2(cos(dock_angle + PI), sin(dock_angle + PI)) * (r * BOSS_DIST_FACTOR)
		boss_arena = {"pos": bc, "radius": BOSS_ARENA_RADIUS}
		var total_slots: int = 0
		for bd3 in bosses_raw:
			total_slots += int((bd3 as Dictionary).get("count", 1))
		var slot: int = 0
		for bd4 in bosses_raw:
			var bdata: Dictionary = bd4 as Dictionary
			var bkind: String = String(bdata.get("kind", "boss"))
			var bcount: int = int(bdata.get("count", 1))
			for j in range(bcount):
				var off: Vector2 = Vector2.ZERO
				if total_slots > 1:
					var ba: float = -PI * 0.5 + TAU * float(slot) / float(total_slots)
					off = Vector2(cos(ba), sin(ba)) * 150.0
				var key: String = bkind if j == 0 else "%s#%d" % [bkind, j]
				boss_spots[key] = bc + off
				slot += 1
	isl["boss_arena"] = boss_arena
	isl["boss_spots"] = boss_spots

	# Тематические домики пиратов (вне хаба, полян, арены и причала).
	if String(isl.get("biome", "")) == "pirate":
		_place_extra_huts(isl, 3, seed_v + 4.2)

	# Убираем авторские декорации, попавшие в поляны, арену или коридор причала.
	isl["props"] = []
	var kept_props: Array = []
	for pd2 in base_props:
		var pr2: Dictionary = pd2 as Dictionary
		var pp2: Vector2 = pr2.get("pos", Vector2.ZERO) as Vector2
		if _decor_zone_clear(isl, pp2, 40.0, false, false) and _decor_spacing_ok(kept_props, pp2, 34.0):
			kept_props.append(pr2)
	isl["props"] = kept_props

	# Тропинки: хаб -> причал, хаб -> поляны, хаб -> арена босса.
	var paths: Array = []
	paths.append(_route_path(isl, _hub_exit_point(isl, dock_angle), dock_start_l - dir * 18.0, true))
	for gd2 in glades:
		var g2: Dictionary = gd2 as Dictionary
		var gp2: Vector2 = g2.get("pos", Vector2.ZERO) as Vector2
		paths.append(_route_path(isl, _hub_exit_point(isl, gp2.angle()), gp2, true))
	if not boss_arena.is_empty():
		var bp3: Vector2 = boss_arena.get("pos", Vector2.ZERO) as Vector2
		paths.append(_route_path(isl, _hub_exit_point(isl, bp3.angle()), bp3, true))
	isl["paths"] = paths

	# Дополнительный статичный декор биома.
	_add_biome_decor(isl, r, seed_v)
	return isl


static func _near_safe_zone(island: Dictionary, p: Vector2, pad: float = 0.0) -> bool:
	for zd in (island.get("safe_zones", []) as Array):
		var z: Dictionary = zd as Dictionary
		if p.distance_to(z.get("pos", Vector2.ZERO) as Vector2) <= float(z.get("radius", 0.0)) + pad:
			return true
	return false


static func _decor_zone_clear(island: Dictionary, p: Vector2, margin: float, avoid_hub: bool, avoid_paths: bool = true) -> bool:
	var r: float = float(island.get("radius", 450.0))
	if p.length() > r * 0.86:
		return false
	if avoid_hub and p.length() < HUB_RADIUS + margin + 40.0:
		return false
	var dir: Vector2 = dock_direction(island)
	var ds: Vector2 = dir * r * 0.80
	var de: Vector2 = dir * (r + 155.0)
	if _dist_point_segment(p, ds - dir * 90.0, de + dir * 50.0) < 110.0 + margin * 0.5:
		return false
	for gd in (island.get("enemy_glades", []) as Array):
		var g: Dictionary = gd as Dictionary
		if p.distance_to(g.get("pos", Vector2.ZERO) as Vector2) < float(g.get("radius", GLADE_RADIUS)) + margin + 40.0:
			return false
	var ba: Dictionary = island.get("boss_arena", {}) as Dictionary
	if not ba.is_empty():
		if p.distance_to(ba.get("pos", Vector2.ZERO) as Vector2) < float(ba.get("radius", BOSS_ARENA_RADIUS)) + margin + 55.0:
			return false
	for nd in (island.get("npcs", []) as Array):
		var n: Dictionary = nd as Dictionary
		if p.distance_to(n.get("pos", Vector2.ZERO) as Vector2) < 90.0 + margin:
			return false
	if blocked_local(p, island):
		return false
	if avoid_paths:
		for pa in (island.get("paths", []) as Array):
			var pts: PackedVector2Array = pa as PackedVector2Array
			for i in range(pts.size() - 1):
				if _dist_point_segment(p, pts[i], pts[i + 1]) < 95.0 + margin:
					return false
	return true


static func _hub_exit_point(island: Dictionary, ang: float) -> Vector2:
	var dir_v: Vector2 = Vector2(cos(ang), sin(ang))
	var r: float = float(island.get("radius", 450.0))
	var base: float = HUB_RADIUS * 1.04
	for k in range(11):
		var p: Vector2 = dir_v * (base + float(k) * 28.0)
		if p.length() > r * 0.84:
			break
		if not blocked_local(p, island):
			return p
	return dir_v * base


static func _curve_clear(island: Dictionary, a: Vector2, mid: Vector2, b: Vector2) -> bool:
	var r: float = float(island.get("radius", 450.0)) * 0.92
	for i in range(19):
		var t: float = float(i) / 18.0
		var p1: Vector2 = a.lerp(mid, t)
		var p2: Vector2 = mid.lerp(b, t)
		var p: Vector2 = p1.lerp(p2, t)
		if p.length() > r:
			return false
		if i > 0 and i < 18 and blocked_local(p, island):
			return false
	return true


static func _route_path(island: Dictionary, a: Vector2, b: Vector2, check_obstacles: bool = true) -> PackedVector2Array:
	var perp: Vector2 = (b - a).orthogonal()
	if perp.length() > 0.001:
		perp = perp.normalized()
	var offsets: Array[float] = [0.0, 80.0, -80.0, 160.0, -160.0, 240.0, -240.0, 320.0, -320.0, 420.0, -420.0, 520.0, -520.0]
	var chosen: Vector2 = (a + b) * 0.5
	if check_obstacles:
		for off in offsets:
			var mid: Vector2 = (a + b) * 0.5 + perp * off
			if _curve_clear(island, a, mid, b):
				chosen = mid
				break
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 18
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var p1: Vector2 = a.lerp(chosen, t)
		var p2: Vector2 = chosen.lerp(b, t)
		pts.append(p1.lerp(p2, t))
	return pts


static func _place_extra_huts(island: Dictionary, count: int, seed_v: float) -> void:
	var r: float = float(island.get("radius", 450.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(seed_v * 1000.0) + 991
	var buildings: Array = island.get("buildings", []) as Array
	var placed: int = 0
	var tries: int = 0
	while placed < count and tries < 180:
		tries += 1
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(0.38, 0.72) * r
		var p: Vector2 = Vector2(cos(ang), sin(ang)) * dist
		if not _decor_zone_clear(island, p, 150.0, true, false):
			continue
		var sz: Vector2 = Vector2(110.0, 82.0)
		var rect_ok: bool = true
		for corner in [Vector2(-sz.x * 0.5, -sz.y * 0.5), Vector2(sz.x * 0.5, -sz.y * 0.5), Vector2(sz.x * 0.5, sz.y * 0.5), Vector2(-sz.x * 0.5, sz.y * 0.5), Vector2.ZERO]:
			if not _decor_zone_clear(island, p + (corner as Vector2), 10.0, true, false):
				rect_ok = false
				break
		if not rect_ok:
			continue
		buildings.append({
			"type": "hut",
			"pos": p,
			"size": sz,
			"roof": Color("#6D3F35").lerp(Color("#8A4B38"), rng.randf_range(0.0, 1.0))
		})
		placed += 1
	island["buildings"] = buildings


static func _decor_spacing_ok(props: Array, p: Vector2, min_d: float) -> bool:
	var d2: float = min_d * min_d
	for pd in props:
		var pr: Dictionary = pd as Dictionary
		var pp: Vector2 = pr.get("pos", Vector2.ZERO) as Vector2
		if p.distance_squared_to(pp) < d2:
			return false
	return true


static func _add_biome_decor(island: Dictionary, r: float, seed_v: float) -> void:
	var biome: String = String(island.get("biome", "meadow"))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(seed_v * 1000.0) + 1777
	var props: Array = island.get("props", []) as Array
	var specs: Array = []
	match biome:
		"meadow":
			specs = [["palm", 14, 1.5, 2.1], ["rock", 10, 1.2, 1.9], ["bush", 16, 1.0, 1.6]]
		"jungle":
			specs = [["palm", 18, 1.6, 2.2], ["bush", 18, 1.2, 1.8], ["rock", 8, 1.2, 1.8]]
		"pirate":
			specs = [["palm", 12, 1.5, 2.1], ["rock", 10, 1.2, 1.9], ["bush", 8, 1.0, 1.5]]
		"desert":
			specs = [["palm", 10, 1.5, 2.1], ["column", 8, 1.6, 2.2], ["rock", 10, 1.3, 2.0]]
		"winter":
			specs = [["pine", 22, 1.7, 2.4], ["snowdrift", 20, 1.2, 2.0], ["rock", 6, 1.2, 1.8]]
		"city":
			specs = [["palm", 14, 1.5, 2.1], ["column", 10, 1.6, 2.2]]
		"fortress":
			specs = [["pine", 10, 1.4, 2.0], ["column", 10, 1.5, 2.1], ["rock", 10, 1.2, 1.9]]
		"sky_lower", "sky_upper":
			specs = [["column", 12, 1.5, 2.1], ["palm", 8, 1.4, 1.9], ["rock", 10, 1.2, 1.8]]
		"prison":
			specs = [["column", 12, 1.5, 2.1], ["rock", 10, 1.2, 1.9], ["pine", 6, 1.3, 1.8]]
		"colosseum":
			specs = [["column", 16, 1.6, 2.3], ["rock", 8, 1.2, 1.8]]
		"volcanic":
			specs = [["lava_crack", 14, 1.3, 2.0], ["rock", 12, 1.3, 2.1], ["column", 6, 1.4, 2.0]]
		"underwater":
			specs = [["coral", 16, 1.4, 2.1], ["rock", 10, 1.2, 1.9], ["column", 8, 1.4, 2.0]]
		"fountain":
			specs = [["palm", 12, 1.5, 2.1], ["column", 12, 1.6, 2.2], ["bush", 8, 1.1, 1.6]]
		_:
			specs = [["palm", 10, 1.4, 2.0], ["rock", 10, 1.2, 1.8]]
	for sp_v in specs:
		var sp: Array = sp_v as Array
		var stype: String = String(sp[0])
		var target: int = int(sp[1])
		var smin: float = float(sp[2])
		var smax: float = float(sp[3])
		var placed: int = 0
		var attempts: int = 0
		while placed < target and attempts < target * 14:
			attempts += 1
			var ang2: float = rng.randf_range(0.0, TAU)
			var dist2: float = rng.randf_range(0.36, 0.86) * r
			var p2: Vector2 = Vector2(cos(ang2), sin(ang2)) * dist2
			if not _decor_zone_clear(island, p2, 30.0, true, true):
				continue
			if not _decor_spacing_ok(props, p2, 72.0):
				continue
			props.append({"type": stype, "pos": p2, "scale": rng.randf_range(smin, smax)})
			placed += 1
	island["props"] = props
