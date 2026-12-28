class_name FruitData
extends RefCounted

## Физические плоды, редкости и три скилла Z / X / C у каждого.


static func mastery_threshold(slot: int) -> float:
	match slot:
		0:
			return 0.0
		1:
			return 20.0
		_:
			return 50.0


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"common":
			return Color("#9FB0BF")
		"uncommon":
			return Color("#43B581")
		"rare":
			return Color("#4A90E2")
		"legendary":
			return Color("#F2B84B")
		_:
			return Color("#FFFFFF")


static func rarity_name(rarity: String) -> String:
	match rarity:
		"common":
			return "Обычный"
		"uncommon":
			return "Необычный"
		"rare":
			return "Редкий"
		"legendary":
			return "Легендарный"
		_:
			return "Неизвестный"


static func fruits() -> Dictionary:
	return {
		"whirlwind": {
			"id": "whirlwind", "name": "Вихрь", "rarity": "common", "color": Color("#8CCBFF"),
			"desc": "Воздушные потоки вокруг бойца.",
			"skills": [
				{"name": "Вихрь", "kind": "whirlwind", "cooldown": 3.5, "desc": "Круговая атака вокруг игрока."},
				{"name": "Порыв", "kind": "burst", "cooldown": 5.0, "desc": "Отбрасывает врагов перед собой."},
				{"name": "Смерч", "kind": "tornado", "cooldown": 8.0, "desc": "Большой смерч с уроном по площади."}
			]
		},
		"slash": {
			"id": "slash", "name": "Разрез", "rarity": "common", "color": Color("#CBD5E1"),
			"desc": "Острые невидимые лезвия.",
			"skills": [
				{"name": "Разрез", "kind": "slash", "cooldown": 2.8, "desc": "Быстрый разрез по дуге."},
				{"name": "Крест", "kind": "cross", "cooldown": 4.5, "desc": "Перекрёстные лезвия вокруг цели."},
				{"name": "Серия", "kind": "flurry", "cooldown": 7.5, "desc": "Три разреза по области."}
			]
		},
		"flame": {
			"id": "flame", "name": "Пламя", "rarity": "uncommon", "color": Color("#FF8A3D"),
			"desc": "Огненные снаряды и волны жара.",
			"skills": [
				{"name": "Огненный шар", "kind": "fireball", "cooldown": 3.2, "desc": "Снаряд с взрывом при попадании."},
				{"name": "Пламенный рывок", "kind": "fire_dash", "cooldown": 5.5, "desc": "Рывок вперёд с ожогом врагов."},
				{"name": "Инферно", "kind": "inferno", "cooldown": 9.0, "desc": "Волна пламени по большой площади."}
			]
		},
		"ice": {
			"id": "ice", "name": "Лёд", "rarity": "uncommon", "color": Color("#8FE3FF"),
			"desc": "Замораживает воду под ногами — можно бежать без лодки.",
			"skills": [
				{"name": "Ледяное копьё", "kind": "ice_shard", "cooldown": 3.0, "desc": "Ледяной снаряд, замедляющий врага."},
				{"name": "Морозный взрыв", "kind": "frost_nova", "cooldown": 5.0, "desc": "Заморозка врагов вокруг игрока."},
				{"name": "Ледяной мост", "kind": "ice_bridge", "cooldown": 8.0, "desc": "Создаёт широкую ледяную площадку на воде."}
			]
		},
		"light": {
			"id": "light", "name": "Свет", "rarity": "rare", "color": Color("#FFE680"),
			"desc": "Скорость света и полёт на C.",
			"skills": [
				{"name": "Световой луч", "kind": "light_beam", "cooldown": 3.0, "desc": "Пробивающий луч по прямой."},
				{"name": "Вспышка", "kind": "flash", "cooldown": 5.0, "desc": "Ослепляет и отбрасывает врагов рядом."},
				{"name": "Полёт", "kind": "flight", "cooldown": 10.0, "desc": "Быстрый полёт над водой и землёй."}
			]
		},
		"magma": {
			"id": "magma", "name": "Магма", "rarity": "rare", "color": Color("#FF5B2E"),
			"desc": "Расплавленная порода и извержения.",
			"skills": [
				{"name": "Магмовый шар", "kind": "magma_ball", "cooldown": 3.8, "desc": "Тяжёлый снаряд с уроном по площади."},
				{"name": "Лавовая волна", "kind": "lava_wave", "cooldown": 6.0, "desc": "Широкая волна магмы перед игроком."},
				{"name": "Извержение", "kind": "eruption", "cooldown": 9.5, "desc": "Несколько взрывов магмы впереди."}
			]
		},
		"thunder": {
			"id": "thunder", "name": "Гром", "rarity": "legendary", "color": Color("#B48CFF"),
			"desc": "Молнии бьют по врагам с неба.",
			"skills": [
				{"name": "Молния", "kind": "bolt", "cooldown": 2.5, "desc": "Удар молнии по ближайшему врагу."},
				{"name": "Громовой удар", "kind": "shock", "cooldown": 5.0, "desc": "Электрическая волна вокруг игрока."},
				{"name": "Гроза", "kind": "storm", "cooldown": 9.0, "desc": "Серия молний по всем врагам рядом."}
			]
		},
		"portal": {
			"id": "portal", "name": "Портал", "rarity": "legendary", "color": Color("#8C7BFF"),
			"desc": "Пространственные скачки и выбор острова на C.",
			"skills": [
				{"name": "Портальный удар", "kind": "portal_strike", "cooldown": 3.2, "desc": "Скачок вперёд с разрезом пространства."},
				{"name": "Пространственный сдвиг", "kind": "portal_shift", "cooldown": 5.5, "desc": "Мгновенный блинк сквозь врагов."},
				{"name": "Телепорт", "kind": "portal_map", "cooldown": 12.0, "desc": "Открывает выбор острова Первого моря."}
			]
		}
	}


static func draw_fruit_icon(canvas: CanvasItem, fruit_id: String, center: Vector2, size: float, time: float) -> void:
	FruitVisuals.draw_fruit_icon(canvas, fruit_id, center, size, time)


static func fruit(fruit_id: String) -> Dictionary:
	var all_fruits: Dictionary = fruits()
	if all_fruits.has(fruit_id):
		return all_fruits[fruit_id] as Dictionary
	return {}


static func fruit_name(fruit_id: String) -> String:
	var data: Dictionary = fruit(fruit_id)
	if data.is_empty():
		return "Нет плода"
	return String(data.get("name", "Плод"))


static func gacha_roll(rng: RandomNumberGenerator) -> Dictionary:
	var roll: float = rng.randf()
	var rarity: String = "common"
	if roll < 0.07:
		rarity = "legendary"
	elif roll < 0.25:
		rarity = "rare"
	elif roll < 0.55:
		rarity = "uncommon"
	var pool: Array[Dictionary] = []
	var all_fruits: Dictionary = fruits()
	for key in all_fruits.keys():
		var item: Dictionary = all_fruits[key] as Dictionary
		if String(item.get("rarity", "")) == rarity:
			pool.append(item)
	if pool.is_empty():
		pool.append(all_fruits["whirlwind"] as Dictionary)
	var picked: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	return picked.duplicate(true)
