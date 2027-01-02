class_name DayTag
extends Control
## 마을 왼쪽 위의 날짜판. 재화 판과 같은 생김새이고, 며칠째인지와 웨이브까지 남은 날을 적는다.

const PLATE: Texture2D = preload("res://assets/art/ui/top_day.png")
const FONT: Font = preload("res://assets/fonts/Galmuri9.ttf")
const DAY_COLOR: Color = Color("f6efdc")
const LEFT_COLOR: Color = Color("e0b65a")

var day_text: String = ""
var left_text: String = ""


func show_day(day: int, days_left: int) -> void:
	day_text = "%d일째" % day
	left_text = "D-%d" % days_left
	tooltip_text = "웨이브까지 %d일" % days_left
	queue_redraw()


func _draw() -> void:
	ResourceBar.draw_plate(self, PLATE)
	_write(day_text, 46.0, 30, DAY_COLOR)
	_write(left_text, 69.0, 20, LEFT_COLOR)


func _write(text: String, y: float, font_size: int, color: Color) -> void:
	draw_string(FONT, Vector2(2.0, y + 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, ResourceBar.SHADE_COLOR)
	draw_string(FONT, Vector2(0.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)
