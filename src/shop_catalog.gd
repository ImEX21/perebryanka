extends RefCounted

const Food = preload("res://food_catalog.gd")
const TILE := Vector2i(200, 136)
const COLUMNS := 6
const ICONS := [
	"burger","cheeseburger","sandwich","apple","banana","fries",
	"cola","water","yogurt","salad","beer","champagne",
	"cognac","medicine","knife","bat","pistol","deagle",
	"ak","rifle","grenade","armor","rpg","machine_gun",
	"master_key","police_master_key","helicopter_key","station_key","vault_drill","parachute",
	"crate","haircut_0","haircut_1","haircut_2","haircut_3","jacket_gray",
	"jacket_brown","jacket_green",
]

static func icon_id(product: Dictionary) -> String:
	match product.kind:
		"food","trade_weapon","sell_weapon": return product.id
		"haircut": return "haircut_%d" % int(product.style)
		"clothes":
			match product.color:
				"#654842": return "jacket_brown"
				"#3d5c50": return "jacket_green"
				_: return "jacket_gray"
		"sell_crate": return "crate"
		_: return product.kind

static func texture(atlas: Texture2D, id: String) -> AtlasTexture:
	if id == "armor_plate":
		var plate := AtlasTexture.new()
		plate.atlas = preload("res://armor_plate.svg")
		plate.region = Rect2(Vector2.ZERO, Vector2(TILE))
		return plate
	if id == "lockpick" or id == "sell_gold":
		var goods := AtlasTexture.new()
		goods.atlas = preload("res://bank_goods.svg")
		goods.region = Rect2(0 if id == "lockpick" else TILE.x, 0, TILE.x, TILE.y)
		goods.filter_clip = true
		return goods
	var i := ICONS.find(id)
	if i < 0 or atlas == null:
		return null
	var thumbnail := AtlasTexture.new()
	thumbnail.atlas = atlas
	@warning_ignore("integer_division")
	thumbnail.region = Rect2(Vector2(Vector2i(i % COLUMNS, i / COLUMNS) * TILE), Vector2(TILE))
	thumbnail.filter_clip = true
	return thumbnail

static func describe(product: Dictionary) -> String:
	if product.has("detail"):
		return product.detail + (" Используется через Tab." if product.kind == "food" else "")
	if product.kind == "food":
		var food: Dictionary = Food.ITEMS[product.id]
		var health := "Восстанавливает до %d ед. здоровья." % food.heal
		return health + (" Помогает снижать вес при регулярных пробежках." if food.healthy else " Частое употребление добавляет вес.") + " Используется через Tab."
	if product.kind == "sell_weapon":
		return "Скупщик заберёт один запасной экземпляр. Основное оружие останется в колесе."
	match icon_id(product):
		"knife": return "Оружие ближнего боя. Занимает общий слот с битой."
		"bat": return "Оружие ближнего боя. Занимает общий слот с ножом."
		"pistol": return "Пистолет на 8 патронов. Можно пользоваться за рулём."
		"deagle": return "Мощный пистолет на 7 патронов. Занимает общий слот с пистолетом."
		"ak": return "Автомат на 30 патронов. Занимает общий слот с М4."
		"grenade": return "Одна осколочная граната. После броска взрывается с задержкой."
		"armor": return "Надевается при покупке и поглощает попадания, пока хватает запаса брони."
		"armor_plate": return "Восстанавливает 50 ед. брони, максимум до 100. Выберите пластину в расходниках через Tab. Сломанный бронежилет нужно заменить."
		"medicine": return "Одна таблетка восстанавливает до 40 ед. здоровья. Используется через Tab."
		"master_key": return "Одноразовый ключ для багажников обычных машин. Взлом занимает 5 секунд."
		"police_master_key": return "Одноразовый ключ для багажников машин милиции. Взлом занимает 5 секунд."
		"helicopter_key": return "Позволяет завести вертолёт и дождаться раскрутки лопастей."
		"station_key": return "Одноразовый ключ от двери в подвал милиции. Вход в подвал даёт три звезды розыска."
		"vault_drill": return "За 15 секунд открывает хранилище банка или арсенал милиции. При установке поднимается тревога."
		"lockpick": return "Открывает одну банковскую ячейку. Внутри могут лежать деньги или ключи."
		"sell_gold": return "Скупщик платит 5 000 ₽ за один слиток. Деньги выдаются наличными."
		"parachute": return "Парашют на спину. Открывается действием «Прыжок» при падении с достаточной высоты."
		"crate": return "Ящик из хранилища милиции. Скупщик платит 200–500 ₽ за штуку."
		"haircut_0","haircut_1","haircut_2","haircut_3": return "Парикмахер сразу меняет причёску на выбранную."
		"jacket_gray","jacket_brown","jacket_green": return "Новая куртка. Надевается сразу после покупки."
	return ""
