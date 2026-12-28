class_name ResourceBar
extends Control
## 마을 아래쪽의 재화 표시. 재화마다 그림, 지금 가진 수, 곧 바뀔 양을 보여준다.

const CELL: Vector2 = Vector2(190.0, 72.0)
const BIG: int = 33
const SMALL: int = 22
const GOOD_COLOR: Color = Color("8fe388")
const BAD_COLOR: Color = Color("ff8c73")
const BACK_COLOR: Color = Color(0.09, 0.07, 0.05, 0.92)

## 이름 -> [지금 가진 수, 곧 바뀔 양을 적은 말, 나쁜 소식인지]
var amounts: Dictionary[String, Array] = {}


## census를 주면 다음 세금도 적는다. soldiers에는 정예와 기술자도 든다.
func show_village(village: Village, soldiers: int, census: Census = null) -> void:
	var food: int = village.harvest() - village.meals(soldiers)
	var total: int = village.people + soldiers
	var tax: String = "" if census == null or total == 0 else "%d일 뒤 +%d" % [census.days_to_tax(total), maxi(census.tax_today(total), 1)]
	amounts = {
		"농부": [village.farmers(), "", false],
		"식량": [village.food, "오늘 %+d" % food, food < 0],
		"금화": [village.gold, tax, false],
		"나무": [village.wood, "", false],
		"돌": [village.stone, "", false],
	}
	# 뼈는 버전 3의 재료라, 처음 얻기 전에는 자리를 차지하지 않는다
	if village.bone > 0:
		amounts["뼈"] = [village.bone, "", false]
	custom_minimum_size = Vector2(CELL.x * amounts.size(), CELL.y)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK_COLOR)
	draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), Color(0.78, 0.6, 0.25), false, 2.0)
	var font: Font = get_theme_default_font()
	var left: float = 0.0
	for key: String in amounts:
		var one: Array = amounts[key]
		draw_set_transform(Vector2(left + 36.0, size.y / 2.0), 0.0, Vector2.ONE * 0.5)
		_draw_icon(key)
		draw_set_transform(Vector2.ZERO)
		draw_string(font, Vector2(left + 70.0, 34.0), str(one[0]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, BIG, Color.WHITE)
		var note: String = one[1] if not one[1].is_empty() else key
		draw_string(font, Vector2(left + 70.0, 62.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SMALL, Color(0.75, 0.72, 0.66) if one[1].is_empty() else (BAD_COLOR if one[2] else GOOD_COLOR))
		left += CELL.x


## 지금 그리는 곳의 원점을 가운데로, 100 x 100 안에 그린다.
func _draw_icon(key: String) -> void:
	match key:
		"농부":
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
