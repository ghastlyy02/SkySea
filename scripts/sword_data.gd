class_name SwordData
extends RefCounted

## Каталог мечей Sable Fruits: цены, редкость, урон, дальность и два навыка Z / X.
## Каждый навык содержит готовые параметры прицеливания (aim / range / radius / half_angle).


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"common":
			return Color("#9FB0BF")
		"uncommon":
			return Color("#43B581")
		"rare":
			return Color("#4A90E2")
		"epic":
			return Color("#B06CF2")
		"legendary":
			return Color("#F2B84B")
		"mythic":
			return Color("#FF6E8A")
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
		"epic":
			return "Эпический"
		"legendary":
			return "Легендарный"
		"mythic":
			return "Мифический"
		_:
			return "Неизвестный"


static func _skill(name: String, kind: String, aim: String, cooldown: float, dmg_mult: float, rng: float, radius: float = 0.0, half_angle: float = 0.0, color: String = "#E8F4FF", desc: String = "") -> Dictionary:
	return {
		"name": name, "kind": kind, "aim": aim, "cooldown": cooldown, "dmg_mult": dmg_mult,
		"range": rng, "radius": radius, "half_angle": half_angle, "color": Color(color), "desc": desc
	}


static func swords() -> Dictionary:
	return {
		"katana": {
			"id": "katana", "name": "Катана", "price": 1000, "rarity": "common",
			"damage": 26.0, "range": 118.0, "color": Color("#E8F4FF"),
			"desc": "Быстрый и точный клинок начинающего мечника.",
			"skills": [
				_skill("Волна клинка", "slash_wave", "linear", 3.0, 1.10, 360.0, 26.0, 0.0, "#9FE7FF", "Летящая волна энергии по прямой."),
				_skill("Серия росы", "spin_slash", "aoe", 4.2, 1.05, 130.0, 125.0, 0.0, "#CBE6FF", "Круговой взмах вокруг героини.")
			]
		},
		"cutlass": {
			"id": "cutlass", "name": "Абордажная сабля", "price": 1000, "rarity": "common",
			"damage": 30.0, "range": 112.0, "color": Color("#CBE6FF"),
			"desc": "Широкий пиратский клинок для абордажных схваток.",
			"skills": [
				_skill("Абордажный замах", "cleave", "cone", 3.2, 1.20, 190.0, 0.0, 0.72, "#FFD08A", "Широкий секущий удар перед собой."),
				_skill("Пиратский рывок", "dash_strike", "linear", 4.6, 1.25, 230.0, 78.0, 0.0, "#FFB86B", "Рывок сквозь врагов с разрезом.")
			]
		},
		"iron_mace": {
			"id": "iron_mace", "name": "Железная булава", "price": 12000, "rarity": "rare",
			"damage": 52.0, "range": 126.0, "color": Color("#B7C3D0"),
			"desc": "Тяжёлая булава, дробящая броню и кости.",
			"skills": [
				_skill("Дробящий удар", "cleave", "cone", 3.6, 1.32, 185.0, 0.0, 0.78, "#C7D2E0", "Сокрушительная дуга с отбрасыванием."),
				_skill("Землетрясение", "ground_breaker", "aoe", 6.0, 1.45, 290.0, 130.0, 0.0, "#E7B77A", "Удар по земле в выбранной точке.")
			]
		},
		"triple_katana": {
			"id": "triple_katana", "name": "Тройная катана", "price": 60000, "rarity": "epic",
			"damage": 72.0, "range": 124.0, "color": Color("#D8C7FF"),
			"desc": "Три клинка в одном вихре — искусство школы трёх лун.",
			"skills": [
				_skill("Три луны", "cross_cut", "cone", 3.8, 1.42, 210.0, 0.0, 0.62, "#D8C7FF", "Три перекрестных разреза перед героиней."),
				_skill("Танец клинков", "tempest", "aoe", 6.8, 1.55, 320.0, 155.0, 0.0, "#BFA4FF", "Вихрь стали в выбранной области.")
			]
		},
		"twin_blades": {
			"id": "twin_blades", "name": "Парные клинки", "price": 12000, "rarity": "rare",
			"damage": 44.0, "range": 108.0, "color": Color("#FFE3A8"),
			"desc": "Два лёгких клинка пустынных танцоров.",
			"skills": [
				_skill("Песчаный крест", "cross_cut", "cone", 3.0, 1.28, 195.0, 0.0, 0.65, "#FFD27A", "Быстрый крест из двух клинков."),
				_skill("Мираж-рывок", "dash_strike", "linear", 4.2, 1.35, 250.0, 74.0, 0.0, "#FFE3A8", "Стремительный рывок сквозь цель.")
			]
		},
		"pipe": {
			"id": "pipe", "name": "Труба", "price": 100000, "rarity": "epic",
			"damage": 78.0, "range": 148.0, "color": Color("#9AD7FF"),
			"desc": "Тяжёлая стальная труба морского мастера.",
			"skills": [
				_skill("Таранный удар", "piercing_thrust", "linear", 3.6, 1.45, 430.0, 44.0, 0.0, "#9AD7FF", "Пробивающий удар по прямой линии."),
				_skill("Громовой обух", "ground_breaker", "aoe", 6.2, 1.55, 310.0, 145.0, 0.0, "#8FD0FF", "Мощный удар по площади.")
			]
		},
		"bo_staff": {
			"id": "bo_staff", "name": "Боевой шест", "price": 100000, "rarity": "epic",
			"damage": 84.0, "range": 156.0, "color": Color("#FFE680"),
			"desc": "Шест, выкованный в кузнице Громовержца. Бьёт молниями.",
			"skills": [
				_skill("Вертушка шеста", "tempest", "aoe", 4.0, 1.30, 170.0, 140.0, 0.0, "#FFE680", "Круговой вихрь древкового оружия."),
				_skill("Небесный удар", "piercing_thrust", "linear", 5.2, 1.65, 460.0, 50.0, 0.0, "#B48CFF", "Дальний пробой с громовым разрядом.")
			]
		},
		"trident": {
			"id": "trident", "name": "Трезубец", "price": 325000, "rarity": "legendary",
			"damage": 120.0, "range": 150.0, "color": Color("#7CE8FF"),
			"desc": "Трёхзубый трезубец повелителя глубин.",
			"skills": [
				_skill("Прилив трезубца", "piercing_thrust", "linear", 3.4, 1.55, 470.0, 54.0, 0.0, "#7CE8FF", "Пронизывающий поток по прямой."),
				_skill("Водоворот", "tempest", "aoe", 6.0, 1.70, 340.0, 170.0, 0.0, "#8FE3FF", "Огромная воронка в выбранной точке.")
			]
		},
		"spirit_blade": {
			"id": "spirit_blade", "name": "Духовный клинок", "price": 750000, "rarity": "mythic",
			"damage": 170.0, "range": 165.0, "color": Color("#E6FBFF"),
			"desc": "Клинок из чистой духовной энергии Города фонтанов.",
			"skills": [
				_skill("Духовный разрез", "slash_wave", "linear", 2.8, 1.75, 520.0, 46.0, 0.0, "#E6FBFF", "Гигантская волна духа по прямой."),
				_skill("Кара духов", "tempest", "aoe", 5.4, 1.90, 380.0, 190.0, 0.0, "#FFE680", "Столб духовной энергии в точке.")
			]
		}
	}


static func sword(sword_id: String) -> Dictionary:
	var all_swords: Dictionary = swords()
	if all_swords.has(sword_id):
		return all_swords[sword_id] as Dictionary
	return {}


static func sword_name(sword_id: String) -> String:
	var data: Dictionary = sword(sword_id)
	if data.is_empty():
		return "Без меча"
	return String(data.get("name", "Меч"))


static func dealer_stock(island_id: String) -> Array[String]:
	match island_id:
		"start":
			return ["katana", "cutlass"]
		"pirate":
			return ["iron_mace", "triple_katana"]
		"desert":
			return ["twin_blades"]
		"winter", "central":
			return ["pipe", "bo_staff"]
		"underwater", "fountain":
			return ["trident", "spirit_blade"]
		_:
			return []
