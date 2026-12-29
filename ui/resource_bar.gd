class_name ResourceBar
extends Control
## 마을 오른쪽 위의 재화. 그림과 가진 수, 그 아래에 하루에 늘거나 주는 양을 적는다. 이름과 자세한 것은 마우스를 올리면 나온다.

const CELL: Vector2 = Vector2(112.0, 60.0)
const BIG: int = 32
const SMALL: int = 16
const GOOD_COLOR: Color = Color("8fe388")
const BAD_COLOR: Color = Color("ff8c73")
const BACK_COLOR: Color = Color(0.09, 0.07, 0.05, 0.92)

## 이름 -> [지금 가진 수, 곧 바뀔 양을 적은 말, 나쁜 소식인지, 이름 옆에 더 적을 말]
var amounts: Dictionary[String, Array] = {}


## soldiers에는 정예와 기술자도 든다.
func show_state(state: RunState, soldiers: int) -> void:
	var village: Village = state.village
	var change: int = village.people_change(soldiers, state.rations_for(soldiers).people_hunger())
	var food: int = maxi(village.harvest() - village.meals(soldiers), -village.food)
	var total: int = village.people + soldiers
	var tax: String = "" if total == 0 else "%d일 뒤 +%d" % [state.census.days_to_tax(total), maxi(state.census.tax_today(total), 1)]
	amounts = {
		"인구": [village.people, "" if change == 0 else "%+d" % change, change < 0, "농사 %d, 건물 %d" % [village.farmers(), village.workers]],
		"식량": [village.food, "%+d" % food, food < 0, "만듦 %d, 먹음 %d" % [village.harvest(), village.meals(soldiers)]],
		"금화": [village.gold, tax, false, "세금"],
		"나무": [village.wood, _average(state.sites.daily(WorksiteRules.Goods.WOOD)), false, ""],
		"돌": [village.stone, _average(state.sites.daily(WorksiteRules.Goods.STONE)), false, ""],
	}
	# 적의 재료는 가진 것만 보여준다. 처음부터 자리를 차지하지 않는다
	var materials: Dictionary[String, int] = {"뼈": village.bone, "철": village.iron, "점액": village.slime}
	for key: String in materials:
		if materials[key] > 0:
			amounts[key] = [materials[key], "", false, ""]
	custom_minimum_size = Vector2(CELL.x * amounts.size(), CELL.y)
	queue_redraw()


## 날마다 다르게 얻는 것은 평균을 적는다.
static func _average(amount: float) -> String:
	return "" if amount <= 0.0 else "약 +%.1f" % amount


func _get_tooltip(at: Vector2) -> String:
	var index: int = int(at.x / CELL.x)
	if index < 0 or index >= amounts.size():
		return ""
	var key: String = amounts.keys()[index]
	return key if amounts[key][3].is_empty() else "%s (%s)" % [key, amounts[key][3]]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK_COLOR)
	draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), Color(0.78, 0.6, 0.25), false, 2.0)
	var font: Font = get_theme_default_font()
	var left: float = 0.0
	for key: String in amounts:
		var one: Array = amounts[key]
		draw_set_transform(Vector2(left + 26.0, 22.0), 0.0, Vector2.ONE * 0.34)
		_draw_icon(key)
		draw_set_transform(Vector2.ZERO)
		draw_string(font, Vector2(left + 48.0, 32.0), str(one[0]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, BIG, Color.WHITE)
		draw_string(font, Vector2(left, 53.0), one[1], HORIZONTAL_ALIGNMENT_CENTER, CELL.x, SMALL, BAD_COLOR if one[2] else GOOD_COLOR)
		left += CELL.x


## 지금 그리는 곳의 원점을 가운데로, 100 x 100 안에 그린다.
func _draw_icon(key: String) -> void:
	match key:
		"인구":
			draw_rect(Rect2(-30.0, 2.0, 60.0, 44.0), WorkerSlot.CLOTH_COLOR)
			draw_circle(Vector2(0.0, -20.0), 24.0, WorkerSlot.SKIN_COLOR)
		"식량":
			TradeCard.draw_picture(self, TradeCard.Picture.FOOD)
		"금화":
			draw_circle(Vector2.ZERO, 40.0, Color("a8741a"))
			draw_circle(Vector2.ZERO, 33.0, Color("f2c230"))
			draw_rect(Rect2(-9.0, -16.0, 18.0, 32.0), Color("a8741a"))
		"나무":
			TradeCard.draw_picture(self, TradeCard.Picture.WOOD)
		"돌":
			TradeCard.draw_picture(self, TradeCard.Picture.STONE)
		"뼈":
			ItemPicture.draw_bone(self)
		"철":
			# 쇳덩이 하나
			draw_colored_polygon([Vector2(-26.0, -20.0), Vector2(26.0, -20.0), Vector2(44.0, 26.0), Vector2(-44.0, 26.0)], Color("6f7f90"))
			draw_colored_polygon([Vector2(-26.0, -20.0), Vector2(26.0, -20.0), Vector2(18.0, -6.0), Vector2(-18.0, -6.0)], Color("c9d6e2"))
		"점액":
			# 방울 하나
			draw_circle(Vector2(0.0, 14.0), 28.0, Color("5fc7b0"))
			draw_colored_polygon([Vector2(0.0, -44.0), Vector2(25.0, 4.0), Vector2(-25.0, 4.0)], Color("5fc7b0"))
			draw_circle(Vector2(-10.0, 12.0), 7.0, Color("d6fff5"))
