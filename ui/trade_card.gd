class_name TradeCard
extends BaseButton
## 펜촉 창의 카드 하나. 가진 것을 그림으로 보여주고, 누르면 pressed가 나온다.
## 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

enum Picture { WOOD, STONE, FOOD, ITEM }

const FONT_SIZE: int = 22
const CARD_SIZE: Vector2 = Vector2(176.0, 200.0)
const HOVER_COLOR: Color = Color(1.0, 0.85, 0.2)

var picture: Picture
## 이름과 가진 수. 예: "나무 3"
var title: String
## 누르면 바뀌는 것. 예: "팔기 2 → 금화 1"
var note: String


func _init(new_picture: Picture, new_title: String, new_note: String, is_ready: bool) -> void:
	picture = new_picture
	title = new_title
	note = new_note
	disabled = not is_ready
	custom_minimum_size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_ready else Control.CURSOR_ARROW


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	draw_rect(box, Color(0.36, 0.28, 0.2) if not disabled else Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(box, HOVER_COLOR if is_hovered() and not disabled else Color(1.0, 1.0, 1.0, 0.25), false, 3.0)
	var shade: Color = Color(0.5, 0.5, 0.5) if disabled else Color.WHITE
	draw_set_transform(Vector2(size.x / 2.0, 66.0))
	match picture:
		Picture.WOOD:
			for at: Vector2 in [Vector2(-26.0, 22.0), Vector2(26.0, 22.0), Vector2(0.0, -20.0)]:
				draw_circle(at, 24.0, Color("6b4526") * shade)
				draw_circle(at, 18.0, Color("c99a62") * shade)
				draw_arc(at, 9.0, 0.0, TAU, 20, Color("6b4526") * shade, 2.0)
		Picture.STONE:
			draw_colored_polygon([Vector2(-48.0, 40.0), Vector2(-36.0, -6.0), Vector2(-4.0, -30.0), Vector2(34.0, -14.0), Vector2(48.0, 40.0)], Color("8d949e") * shade)
			draw_colored_polygon([Vector2(-36.0, -6.0), Vector2(-4.0, -30.0), Vector2(34.0, -14.0), Vector2(-6.0, 6.0)], Color("b4bac2") * shade)
		Picture.FOOD:
			for i: int in 5:
				var top: Vector2 = Vector2((i - 2) * 20.0, -30.0 + absf(i - 2) * 6.0)
				draw_line(top, Vector2((i - 2) * 6.0, 46.0), Color("b5953c") * shade, 4.0)
				draw_circle(top, 10.0, Color("f2c230") * shade)
			draw_rect(Rect2(-20.0, 10.0, 40.0, 9.0), Color("a83232") * shade)
		Picture.ITEM:
			draw_rect(Rect2(-44.0, -14.0, 88.0, 54.0), Color("7a5230") * shade)
			draw_rect(Rect2(-44.0, -30.0, 88.0, 20.0), Color("946740") * shade)
			draw_rect(Rect2(-8.0, -16.0, 16.0, 18.0), Color("c79a3f") * shade)
	draw_set_transform(Vector2.ZERO)
	for line: Array in [[title, 152.0], [note, 184.0]]:
		draw_string(get_theme_default_font(), Vector2(0.0, line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color(0.6, 0.6, 0.6) if disabled else Color.WHITE)
