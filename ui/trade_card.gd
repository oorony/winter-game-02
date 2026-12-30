class_name TradeCard
extends BaseButton
## 펜촉 창의 카드 하나. 가진 것을 그림으로 보여주고, 누르면 pressed가 나온다.
## 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

enum Picture { WOOD, STONE, FOOD, ITEM, BONE, IRON, DEFENSE }

const FONT_SIZE: int = 16
const LINE_HEIGHT: float = 30.0
const CARD_SIZE: Vector2 = Vector2(176.0, 200.0)
const HOVER_COLOR: Color = Color(1.0, 0.85, 0.2)

var picture: Picture
## 이름과 가진 수. 예: "나무 3"
var title: String
## 누르면 바뀌는 것. 예: "2 → 금화 1". 여러 줄이어도 된다
var note: String
## picture가 ITEM이나 DEFENSE일 때 그릴 장비나 방어시설
var item_id: StringName


func _init(new_picture: Picture, new_title: String, new_note: String, is_ready: bool, new_item_id: StringName = &"") -> void:
	picture = new_picture
	title = new_title
	note = new_note
	item_id = new_item_id
	disabled = not is_ready
	custom_minimum_size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_ready else Control.CURSOR_ARROW


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	draw_rect(box, Color(0.36, 0.28, 0.2) if not disabled else Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(box, HOVER_COLOR if is_hovered() and not disabled else Color(1.0, 1.0, 1.0, 0.25), false, 3.0)
	var shade: Color = Color(0.5, 0.5, 0.5) if disabled else Color.WHITE
	var lines: PackedStringArray = PackedStringArray([title]) + note.split("\n")
	# 줄이 많으면 글자를 가리지 않게 그림을 줄인다
	var room: float = size.y - 10.0 - lines.size() * LINE_HEIGHT
	draw_set_transform(Vector2(size.x / 2.0, room / 2.0 + 4.0), 0.0, Vector2.ONE * minf(room / 100.0, 1.0))
	if picture == Picture.ITEM:
		ItemPicture.draw_on(self, item_id, shade)
	elif picture == Picture.DEFENSE:
		var look: Vector2 = DefenseArt.SIZES[item_id]
		draw_set_transform(Vector2(size.x / 2.0, room / 2.0 + 4.0), 0.0, Vector2.ONE * minf((room - 12.0) / look.y, 1.4))
		DefenseArt.draw(self, item_id, Rect2(-look / 2.0, look), shade)
	else:
		draw_picture(self, picture, shade)
	draw_set_transform(Vector2.ZERO)
	for i: int in lines.size():
		draw_string(get_theme_default_font(), Vector2(0.0, size.y - 14.0 - (lines.size() - 1 - i) * LINE_HEIGHT), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color(0.6, 0.6, 0.6) if disabled else Color.WHITE)


## 재료 그림. 지금 그리는 곳의 원점을 가운데로, 100 x 100 안에 그린다.
static func draw_picture(canvas: CanvasItem, kind: Picture, shade: Color = Color.WHITE) -> void:
	match kind:
		Picture.WOOD:
			for at: Vector2 in [Vector2(-26.0, 22.0), Vector2(26.0, 22.0), Vector2(0.0, -20.0)]:
				canvas.draw_circle(at, 24.0, Color("6b4526") * shade)
				canvas.draw_circle(at, 18.0, Color("c99a62") * shade)
				canvas.draw_arc(at, 9.0, 0.0, TAU, 20, Color("6b4526") * shade, 2.0)
		Picture.STONE:
			canvas.draw_colored_polygon([Vector2(-48.0, 40.0), Vector2(-36.0, -6.0), Vector2(-4.0, -30.0), Vector2(34.0, -14.0), Vector2(48.0, 40.0)], Color("8d949e") * shade)
			canvas.draw_colored_polygon([Vector2(-36.0, -6.0), Vector2(-4.0, -30.0), Vector2(34.0, -14.0), Vector2(-6.0, 6.0)], Color("b4bac2") * shade)
		Picture.FOOD:
			for i: int in 5:
				var top: Vector2 = Vector2((i - 2) * 20.0, -30.0 + absf(i - 2) * 6.0)
				canvas.draw_line(top, Vector2((i - 2) * 6.0, 46.0), Color("b5953c") * shade, 4.0)
				canvas.draw_circle(top, 10.0, Color("f2c230") * shade)
			canvas.draw_rect(Rect2(-20.0, 10.0, 40.0, 9.0), Color("a83232") * shade)
		Picture.BONE:
			ItemPicture.draw_bone(canvas, shade)
		Picture.IRON:
			ItemPicture.draw_iron(canvas, shade)
