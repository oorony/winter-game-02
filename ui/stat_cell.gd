class_name StatCell
extends Control
## 병력 명부의 능력치 한 칸: 그림, 이름, 숫자.

const SIZE: Vector2 = Vector2(202.0, 40.0)

var stat: String
var value: String
var icon: Texture2D


func _init(new_stat: String, new_value: String, new_icon: Texture2D) -> void:
	stat = new_stat
	value = new_value
	icon = new_icon
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), BookArt.PAGE_LIGHT)
	BookArt.rect(self, 0.0, 0.0, SIZE.x, 2.0, BookArt.PAGE_EDGE)
	BookArt.rect(self, 0.0, SIZE.y - 2.0, SIZE.x, 2.0, BookArt.WOOD_DEEP)
	BookArt.picture(self, icon, Vector2(4.0, 8.0))
	BookArt.text(self, stat, Vector2(34.0, 10.0), BookArt.PAPER, BookArt.SMALL)
	BookArt.digits(self, value, SIZE.x - 8.0, 10.0, UnitInfo.NUMBER_COLORS.get(stat, BookArt.PAPER))
