class_name ResourceBar
extends Control
## 마을 오른쪽 위의 재화. 그림과 가진 수, 그 오른쪽에 하루에 늘거나 주는 양을 적는다. 이름과 자세한 것은 마우스를 올리면 나온다.
## 적에게서 얻는 재료(뼈, 철, 점액)는 여기 두지 않는다. 대장간과 거래 창에서 본다.

const PLATE: Texture2D = preload("res://assets/art/ui/top_goods.png")
const ICONS: Texture2D = preload("res://assets/art/ui/top_goods_icons.png")
const FONT: Font = preload("res://assets/fonts/Galmuri7.ttf")
const FONT_SIZE: int = 16
## 도트 한 칸의 크기 (px)
const DOT: float = 2.0
## 그림 한 칸의 크기 (도트)
const ICON_CELL: Vector2 = Vector2(17.0, 15.0)
## 그림마다의 폭 (도트). 그 옆에 숫자가 붙는다
const ICON_WIDTHS: Array[float] = [15.0, 15.0, 17.0, 17.0, 16.0]
## 칸의 경계 (px). 네 자리 수와 가장 긴 변화가 들어갈 폭을 늘 비워 두어서, 수가 늘어도 자리가 움직이지 않는다
const EDGES: Array[float] = [11.0, 139.0, 277.0, 463.0, 621.0, 777.0]
const PAD: float = 8.0
const MIDDLE_Y: float = 32.0
const TEXT_COLOR: Color = Color("f6efdc")
const SHADE_COLOR: Color = Color("1b1822")
const GOOD_COLOR: Color = Color("a9cf78")
const BAD_COLOR: Color = Color("f0866a")
const DROP_SHADOW: Color = Color(0.08, 0.05, 0.1, 0.42)

## 이름 -> [지금 가진 수, 곧 바뀔 양을 적은 말, 나쁜 소식인지, 이름 옆에 더 적을 말]. 그림도 이 순서다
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
	queue_redraw()


## 날마다 다르게 얻는 것은 평균을 적는다.
static func _average(amount: float) -> String:
	return "" if amount <= 0.0 else "약 +%.1f" % amount


## 도트 그림을 두 배로, 오른쪽 아래로 진 그림자와 함께 그린다.
static func draw_plate(on: CanvasItem, plate: Texture2D) -> void:
	on.draw_texture_rect(plate, Rect2(Vector2(4.0, 6.0), plate.get_size() * DOT), false, DROP_SHADOW)
	on.draw_texture_rect(plate, Rect2(Vector2.ZERO, plate.get_size() * DOT), false)


func _get_tooltip(at: Vector2) -> String:
	for i: int in amounts.size():
		if at.x >= EDGES[i] and at.x < EDGES[i + 1]:
			var key: String = amounts.keys()[i]
			return key if amounts[key][3].is_empty() else "%s (%s)" % [key, amounts[key][3]]
	return ""


func _draw() -> void:
	draw_plate(self, PLATE)
	for i: int in amounts.size():
		var one: Array = amounts.values()[i]
		var number: String = str(one[0])
		var left: float = EDGES[i] + PAD
		draw_texture_rect_region(ICONS, Rect2(Vector2(left, MIDDLE_Y - ICON_CELL.y), ICON_CELL * DOT), Rect2(Vector2(ICON_CELL.x * i, 0.0), ICON_CELL))
		left += ICON_WIDTHS[i] * DOT + 4.0
		_write(number, left, TEXT_COLOR)
		_write(one[1], left + _width(number) + 6.0, BAD_COLOR if one[2] else GOOD_COLOR)


func _width(text: String) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x


func _write(text: String, x: float, color: Color) -> void:
	var at: Vector2 = Vector2(roundf(x), MIDDLE_Y + 7.0)
	draw_string(FONT, at + Vector2(DOT, DOT), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, SHADE_COLOR)
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, color)
