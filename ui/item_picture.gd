class_name ItemPicture
extends RefCounted
## 장비 그림. 지금은 코드로 그린 임시 그림이고, 에셋이 정해지면 바꾼다.

const WOOD: Color = Color("b98a52")
const DARK: Color = Color("6b4526")
const BONE: Color = Color("efe8d2")
const BONE_DARK: Color = Color("a3987a")
const IRON: Color = Color("aab7c4")
const IRON_DARK: Color = Color("566272")


## 지금 그리는 곳의 원점을 가운데로, 90 x 90 안에 그린다.
static func draw_on(canvas: CanvasItem, id: StringName, shade: Color) -> void:
	# 뼈 장비와 철 장비는 나무 장비와 모양이 같고 색이 다르다
	var wood: Color = WOOD * shade
	var dark: Color = DARK * shade
	if id.begins_with("bone_"):
		wood = BONE * shade
		dark = BONE_DARK * shade
	elif id.begins_with("iron_"):
		wood = IRON * shade
		dark = IRON_DARK * shade
	match StringName(id.trim_prefix("bone_").trim_prefix("iron_")):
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


## 재료인 뼈. 지금 그리는 곳의 원점을 가운데로, 90 x 90 안에 그린다.
static func draw_bone(canvas: CanvasItem, shade: Color = Color.WHITE) -> void:
	canvas.draw_line(Vector2(-22.0, 22.0), Vector2(22.0, -22.0), BONE * shade, 16.0)
	for at: Vector2 in [Vector2(-32.0, 18.0), Vector2(-18.0, 32.0), Vector2(32.0, -18.0), Vector2(18.0, -32.0)]:
		canvas.draw_circle(at, 13.0, BONE * shade)


## 재료인 철. 지금 그리는 곳의 원점을 가운데로, 90 x 90 안에 그린다.
static func draw_iron(canvas: CanvasItem, shade: Color = Color.WHITE) -> void:
	canvas.draw_colored_polygon([Vector2(-26.0, -20.0), Vector2(26.0, -20.0), Vector2(44.0, 26.0), Vector2(-44.0, 26.0)], Color("6f7f90") * shade)
	canvas.draw_colored_polygon([Vector2(-26.0, -20.0), Vector2(26.0, -20.0), Vector2(18.0, -6.0), Vector2(-18.0, -6.0)], Color("c9d6e2") * shade)
