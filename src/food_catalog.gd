extends RefCounted

const DRINKS := ["beer", "champagne", "cognac"]
const ITEMS := {
	"beer": {"label":"Пиво","price":18,"detail":"Один удар в ближнем бою · 60 сек."},
	"champagne": {"label":"Шампанское","price":45,"detail":"Мир замедляется, игрок и его машина ускоряются · 60 сек."},
	"cognac": {"label":"Коньяк","price":65,"detail":"Один выстрел из огнестрельного оружия · 60 сек."},
	"burger":{"label":"Бургер","price":7,"heal":24,"healthy":false},
	"cola":{"label":"Кола","price":3,"heal":6,"healthy":false},
	"sandwich":{"label":"Бутерброд","price":4,"heal":16,"healthy":false},
	"cheeseburger":{"label":"Чизбургер","price":8,"heal":28,"healthy":false},
	"apple":{"label":"Яблоко","price":2,"heal":12,"healthy":true},
	"fries":{"label":"Картошка фри","price":4,"heal":14,"healthy":false},
	"water":{"label":"Вода","price":2,"heal":7,"healthy":true},
	"banana":{"label":"Банан","price":3,"heal":15,"healthy":true},
	"salad":{"label":"Салат","price":5,"heal":20,"healthy":true},
	"yogurt":{"label":"Йогурт","price":4,"heal":14,"healthy":true}
}
