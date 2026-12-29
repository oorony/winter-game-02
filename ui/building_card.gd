class_name BuildingCard
extends BaseButton
## 건물 보기(1)의 아래쪽 바에 뜨는 건물 하나의 카드. 누르면 그 건물로 화면이 움직인다.

const FONT_SIZE: int = 16
const CARD_SIZE: Vector2 = Vector2(104.0, 116.0)
const PICTURE: Rect2 = Rect2(4.0, 4.0, 96.0, 86.0)

var kind: Buildings.Kind
var _picture: TownArt.Thing


func _init(new_kind: Buildings.Kind) -> void:
	kind = new_kind
	_picture = TownArt.castle() if kind == Buildings.Kind.CASTLE else TownArt.building_at(TownPlan.name_of(kind), Vector2.ZERO)
	custom_minimum_size = CARD_SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	draw_rect(box, Color(0.36, 0.28, 0.2))
	# 도트가 뭉개지지 않게 줄이지 않는다. 칸보다 큰 그림은 아래쪽 가운데만, 본성은 지붕만 보인다
	var seen: Vector2 = _picture.region.size.min(PICTURE.size)
	var from: Vector2 = Vector2((_picture.region.size.x - seen.x) / 2.0, 0.0 if kind == Buildings.Kind.CASTLE else _picture.region.size.y - seen.y).round()
	var at: Vector2 = Vector2(PICTURE.get_center().x - seen.x / 2.0, PICTURE.end.y - seen.y).round()
	draw_texture_rect_region(_picture.texture, Rect2(at, seen), Rect2(_picture.region.position + from, seen))
	draw_rect(box, Color(1.0, 0.85, 0.2) if is_hovered() else Color(1.0, 1.0, 1.0, 0.25), false, 3.0)
	draw_string(get_theme_default_font(), Vector2(0.0, 108.0), Buildings.NAMES[kind], HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color.WHITE)
