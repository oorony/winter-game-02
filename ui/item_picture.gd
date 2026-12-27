class_name ItemPicture
extends RefCounted
## 장비 그림. 지금은 코드로 그린 임시 그림이고, 에셋이 정해지면 바꾼다.

const WOOD: Color = Color("b98a52")
const DARK: Color = Color("6b4526")


## 지금 그리는 곳의 원점을 가운데로, 90 x 90 안에 그린다.
static func draw_on(canvas: CanvasItem, id: StringName, shade: Color) -> void:
	var wood: Color = WOOD * shade
	var dark: Color = DARK * shade
	match id:
		&"sword":
			canvas.draw_line(Vector2(-10.0, 14.0), Vector2(32.0, -40.0), wood, 14.0)
			canvas.draw_line(Vector2(-26.0, 0.0), Vector2(4.0, 24.0), dark, 8.0)
			canvas.draw_line(Vector2(-12.0, 14.0), Vector2(-30.0, 38.0), dark, 9.0)
		&"spear":
			canvas.draw_line(Vector2(-34.0, 42.0), Vector2(22.0, -26.0), dark, 7.0)
			canvas.draw_colored_polygon([Vector2(38.0, -46.0), Vector2(30.0, -14.0), Vector2(8.0, -32.0)], wood)
		&"shield":
			canvas.draw_circle(Vector2.ZERO, 42.0, dark)
			canvas.draw_circle(Vector2.ZERO, 35.0, wood)
			canvas.draw_circle(Vector2.ZERO, 10.0, dark)
		&"armor":
			canvas.draw_colored_polygon([Vector2(-42.0, -36.0), Vector2(-14.0, -40.0), Vector2(0.0, -26.0), Vector2(14.0, -40.0), Vector2(42.0, -36.0), Vector2(30.0, -6.0), Vector2(28.0, 42.0), Vector2(-28.0, 42.0), Vector2(-30.0, -6.0)], wood)
			for y: float in [-4.0, 12.0, 28.0]:
				canvas.draw_line(Vector2(-28.0, y), Vector2(28.0, y), dark, 3.0)
		&"staff":
			canvas.draw_line(Vector2(-22.0, 44.0), Vector2(14.0, -20.0), dark, 8.0)
			canvas.draw_circle(Vector2(20.0, -30.0), 15.0, Color("8f6be0") * shade)
		_:
			canvas.draw_rect(Rect2(-40.0, -30.0, 80.0, 64.0), wood)
