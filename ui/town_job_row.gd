class_name TownJobRow
extends BaseButton
## 마을 왼쪽 위의 진행 중인 일 한 줄. 그림과 이름, 그리고 날이나 훈련 자리를 칸으로 보여준다. 누르면 pressed가 나온다.

const WIDTH: float = 250.0
const ICON_WIDTH: float = 44.0
const FONT_SIZE: int = 16
const TITLE_HEIGHT: float = 26.0
const DAY_CELL: Vector2 = Vector2(24.0, 14.0)
const PLACE_CELL: Vector2 = Vector2(34.0, 34.0)
## 훈련 자리 하나와 그 오른쪽의 남은 날
const PLACE_STEP: float = 64.0
const GAP: float = 4.0
const BACK_COLOR: Color = Color(0.09, 0.07, 0.05, 0.85)
const EMPTY_COLOR: Color = Color(1.0, 1.0, 1.0, 0.16)
const EDGE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.45)

var title: String
var look: TownIcon.Look
## 며칠짜리 일이고 며칠이 지났는지. 훈련이면 0
var days: int = 0
var days_done: int = 0
## 훈련 자리마다 누가 있는지와 남은 날. 빈자리는 null이고, 병종을 고를 농부는 "!"다
var places: Array[TrainingGround.Trainee] = []
var place_notes: PackedStringArray = []


func _init(new_look: TownIcon.Look, new_title: String) -> void:
	look = new_look
	title = new_title
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	var icon: TownIcon = TownIcon.small(look, ICON_WIDTH)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(6.0, 4.0)
	icon.size = icon.custom_minimum_size
	add_child(icon)


static func of_job(job: DayJob, new_look: TownIcon.Look) -> TownJobRow:
	var row: TownJobRow = TownJobRow.new(new_look, job.title)
	row.days = job.days
	row.days_done = job.days - job.days_left
	row.tooltip_text = "%d일 남음" % job.days_left
	row.custom_minimum_size = Vector2(WIDTH, ICON_WIDTH + 8.0)
	return row


static func of_training(training: TrainingGround) -> TownJobRow:
	var all: int = training.places.size()
	var row: TownJobRow = TownJobRow.new(TownIcon.Look.TRAINING, "훈련 %d/%d" % [all - training.free_places(), all])
	for i: int in all:
		row.places.append(training.places[i])
		row.place_notes.append("" if training.places[i] == null else "!" if training.is_ready(i) else "%d일" % training.days_left(i))
	row.custom_minimum_size = Vector2(WIDTH, TITLE_HEIGHT + PLACE_CELL.y + 10.0)
	return row


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK_COLOR)
	if is_hovered():
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), TownIcon.HOVER, false, 2.0)
	var left: float = ICON_WIDTH + 14.0
	draw_string(get_theme_default_font(), Vector2(left, 24.0), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - left - 4.0, FONT_SIZE, Color.WHITE)
	# 오래 걸리는 일도 한 줄에 들어오게 칸을 좁힌다
	var day_width: float = minf(DAY_CELL.x, (size.x - left - 6.0) / maxi(days, 1) - GAP)
	for i: int in days:
		var box: Rect2 = Rect2(left + i * (day_width + GAP), TITLE_HEIGHT + 6.0, day_width, DAY_CELL.y)
		draw_rect(box, TownIcon.COLORS[look].lightened(0.35) if i < days_done else EMPTY_COLOR)
		draw_rect(box, EDGE_COLOR, false, 1.0)
	for i: int in places.size():
		var box: Rect2 = Rect2(Vector2(left + i * PLACE_STEP, TITLE_HEIGHT + 4.0), PLACE_CELL)
		var one: TrainingGround.Trainee = places[i]
		var color: Color = EMPTY_COLOR
		if one != null:
			color = TrainingCard.FARMER_COLOR if one.soldier == null else one.soldier.unit.color
		draw_rect(box, color)
		draw_rect(box, EDGE_COLOR, false, 1.0)
		if one == null:
			continue
		if one.soldier == null:
			var region: Rect2 = TownArt.farmer_region(0)
			draw_texture_rect_region(TownArt.RESIDENTS, Rect2((box.get_center() - region.size / 2.0).round(), region.size), region)
		else:
			TrainingCard.draw_unit(self, one.soldier.unit, box.grow(-4.0))
		draw_string(get_theme_default_font(), Vector2(box.end.x + 3.0, box.end.y - 10.0), place_notes[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, TrainingCard.PICKED_COLOR if one.soldier == null and place_notes[i] == "!" else Color.WHITE)
