class_name PlanCard
extends BaseButton
## 건설소에서 지을 건물 하나를 고르는 카드. 건물 그림과 이름, 드는 날과 금화를 보여준다. 지을 수 없으면 까닭을 적고 어둡게 한다.

const FONT_SIZE: int = 16
const CARD_SIZE: Vector2 = Vector2(152.0, 190.0)
const PICTURE: Rect2 = Rect2(8.0, 8.0, 136.0, 112.0)

var plan: BuildPlan
## 그림을 여기서 들고 있어야 그려진 뒤에 지워지지 않는다
var _picture: TownArt.Thing
var _lines: PackedStringArray = []


func _init(builders: Builders, new_plan: BuildPlan) -> void:
	plan = new_plan
	_picture = TownArt.building_at(TownPlan.name_of(plan.kind), Vector2.ZERO)
	var why: String = builders.why_not(plan)
	disabled = not why.is_empty()
	_lines = [Buildings.NAMES[plan.kind], "%d일  금화 %d" % [builders.days_for(plan.days), plan.gold], why]
	custom_minimum_size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## 카드에 적힌 글
func text() -> String:
	return "\n".join(_lines)


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	draw_rect(box, Color(0.36, 0.28, 0.2))
	draw_rect(box, Color(1.0, 0.85, 0.2) if is_hovered() and not disabled else Color(1.0, 1.0, 1.0, 0.25), false, 3.0)
	# 그림은 원래 크기 그대로, 칸의 아래쪽에 세운다
	var at: Vector2 = Vector2(PICTURE.get_center().x - _picture.body.size.x / 2.0, PICTURE.end.y - _picture.body.size.y).round()
	draw_texture_rect_region(_picture.texture, Rect2(at, _picture.body.size), _picture.region, Color(0.45, 0.45, 0.45) if disabled else Color.WHITE)
	for i: int in _lines.size():
		var color: Color = VillagePanel.WARNING_COLOR if i == 2 else (Color(0.6, 0.6, 0.6) if disabled else Color.WHITE)
		draw_string(get_theme_default_font(), Vector2(0.0, 138.0 + i * 22.0), _lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, color)
