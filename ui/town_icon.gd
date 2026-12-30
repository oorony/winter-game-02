class_name TownIcon
extends BaseButton
## 마을 위에 뜨는 둥근 버튼. 할 일과 이벤트를 그림과 색으로 구별한다. 누르면 pressed가 나온다.
## 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

enum Look { TRAINING, PAPERS, SCOUT, FORGE, BUILDER, END, MIGRANTS, DROUGHT, PLAGUE, ANGER, NEWS, REPORT, REPAIR, RESEARCH, HARVEST, RATS, THIEF, PEDDLER, INN, STRANGER }

const NAMES: Dictionary[Look, String] = {
	Look.TRAINING: "훈련", Look.PAPERS: "서류", Look.SCOUT: "정찰", Look.FORGE: "대장간", Look.BUILDER: "건설소", Look.END: "하루 보내기",
	Look.MIGRANTS: "많은 이주민", Look.DROUGHT: "가뭄", Look.PLAGUE: "전염병", Look.ANGER: "마을의 불만", Look.NEWS: "새 소식", Look.REPORT: "정찰 보고", Look.REPAIR: "수리", Look.RESEARCH: "연구",
	Look.HARVEST: "풍년", Look.RATS: "쥐 떼", Look.THIEF: "좀도둑", Look.PEDDLER: "떠돌이 상인", Look.INN: "여관", Look.STRANGER: "눈에 띄는 이주민",
}
const COLORS: Dictionary[Look, Color] = {
	Look.TRAINING: Color("a8423a"), Look.PAPERS: Color("8a6a35"), Look.SCOUT: Color("2f6f8f"), Look.FORGE: Color("9a5520"), Look.BUILDER: Color("4f7a3a"), Look.END: Color("3a3560"),
	Look.MIGRANTS: Color("4f7a3a"), Look.DROUGHT: Color("b07a1e"), Look.PLAGUE: Color("6d3f86"), Look.ANGER: Color("a8423a"), Look.NEWS: Color("2f6f8f"), Look.REPORT: Color("2f6f8f"), Look.REPAIR: Color("5c6675"), Look.RESEARCH: Color("6d3f86"),
	Look.HARVEST: Color("4f7a3a"), Look.RATS: Color("7a5a48"), Look.THIEF: Color("3a3f52"), Look.PEDDLER: Color("8a6a35"), Look.INN: Color("a8702a"), Look.STRANGER: Color("4f6a5a"),
}
const LIGHT: Color = Color("f4e8cc")
const EDGE: Color = Color("c79a3f")
const HOVER: Color = Color(1.0, 0.9, 0.55)
const FONT_SIZE: int = 16

@export var look: Look = Look.TRAINING:
	set(value):
		look = value
		tooltip_text = "" if has_name else NAMES[look]
		queue_redraw()
## 그림 아래에 이름을 적을지. 큰 버튼에만 적는다
@export var has_name: bool = false


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## 작은 버튼을 하나 만든다.
static func small(new_look: Look, width: float) -> TownIcon:
	var icon: TownIcon = TownIcon.new()
	icon.look = new_look
	icon.custom_minimum_size = Vector2(width, width)
	return icon


## 둥근 그림의 바깥은 눌리지 않는다.
func _has_point(point: Vector2) -> bool:
	return point.distance_to(size / 2.0) <= minf(size.x, size.y) / 2.0


func _draw() -> void:
	var radius: float = minf(size.x, size.y) / 2.0
	draw_circle(size / 2.0, radius, HOVER if is_hovered() else EDGE)
	draw_circle(size / 2.0, radius * 0.92, COLORS[look])
	# 그림은 100 x 100 안에 그리고 크기에 맞춰 줄인다
	draw_set_transform(size / 2.0 - Vector2(0.0, radius * 0.24 if has_name else 0.0), 0.0, Vector2.ONE * radius / (90.0 if has_name else 72.0))
	_draw_picture()
	draw_set_transform(Vector2.ZERO)
	if has_name:
		draw_string(get_theme_default_font(), Vector2(0.0, size.y / 2.0 + radius * 0.55), NAMES[look], HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color.WHITE)


func _draw_picture() -> void:
	match look:
		Look.TRAINING, Look.ANGER:
			# 엇갈린 칼 두 자루
			for side: float in [-1.0, 1.0]:
				draw_line(Vector2(-30.0 * side, 34.0), Vector2(32.0 * side, -38.0), LIGHT, 9.0)
				draw_line(Vector2(-34.0 * side, 10.0), Vector2(-8.0 * side, 32.0), LIGHT, 7.0)
		Look.PAPERS, Look.NEWS:
			draw_rect(Rect2(-28.0, -38.0, 56.0, 76.0), LIGHT)
			for i: int in 4:
				draw_line(Vector2(-18.0, -22.0 + i * 15.0), Vector2(18.0 - (i % 2) * 10.0, -22.0 + i * 15.0), COLORS[look], 5.0)
		Look.SCOUT, Look.REPORT:
			# 나침반
			draw_circle(Vector2.ZERO, 40.0, LIGHT)
			draw_colored_polygon([Vector2(18.0, -28.0), Vector2(9.0, 7.0), Vector2(-9.0, -7.0)], Color("a83232"))
			draw_colored_polygon([Vector2(-18.0, 28.0), Vector2(9.0, 7.0), Vector2(-9.0, -7.0)], COLORS[look])
		Look.FORGE:
			# 모루
			draw_colored_polygon([Vector2(-44.0, -22.0), Vector2(36.0, -22.0), Vector2(36.0, -2.0), Vector2(12.0, 6.0), Vector2(12.0, 18.0), Vector2(26.0, 34.0), Vector2(-26.0, 34.0), Vector2(-12.0, 18.0), Vector2(-12.0, 6.0)], LIGHT)
		Look.BUILDER:
			# 망치
			draw_line(Vector2(-26.0, 36.0), Vector2(12.0, -14.0), LIGHT, 11.0)
			draw_colored_polygon([Vector2(-14.0, -30.0), Vector2(4.0, -44.0), Vector2(38.0, -6.0), Vector2(22.0, 10.0)], LIGHT)
		Look.REPAIR:
			# 벽돌
			for brick: Rect2 in [Rect2(-38.0, -30.0, 34.0, 17.0), Rect2(0.0, -30.0, 38.0, 17.0), Rect2(-38.0, -9.0, 18.0, 17.0), Rect2(-16.0, -9.0, 34.0, 17.0), Rect2(22.0, -9.0, 16.0, 17.0), Rect2(-38.0, 12.0, 34.0, 17.0), Rect2(0.0, 12.0, 38.0, 17.0)]:
				draw_rect(brick, LIGHT)
		Look.RESEARCH:
			# 약병
			draw_rect(Rect2(-9.0, -42.0, 18.0, 30.0), LIGHT)
			draw_colored_polygon([Vector2(-9.0, -14.0), Vector2(9.0, -14.0), Vector2(34.0, 34.0), Vector2(-34.0, 34.0)], LIGHT)
			draw_colored_polygon([Vector2(-17.0, 10.0), Vector2(17.0, 10.0), Vector2(26.0, 28.0), Vector2(-26.0, 28.0)], COLORS[look])
		Look.END:
			# 초승달
			draw_circle(Vector2.ZERO, 36.0, LIGHT)
			draw_circle(Vector2(16.0, -10.0), 31.0, COLORS[look])
		Look.MIGRANTS:
			for at: Vector2 in [Vector2(-24.0, 4.0), Vector2(24.0, 4.0), Vector2(0.0, -6.0)]:
				draw_circle(at + Vector2(0.0, -16.0), 13.0, LIGHT)
				draw_rect(Rect2(at + Vector2(-14.0, 0.0), Vector2(28.0, 32.0)), LIGHT)
		Look.STRANGER:
			# 두건을 쓴 한 사람
			draw_circle(Vector2(0.0, -16.0), 22.0, LIGHT)
			draw_circle(Vector2(0.0, -12.0), 13.0, COLORS[look])
			draw_colored_polygon([Vector2(-16.0, 4.0), Vector2(16.0, 4.0), Vector2(32.0, 40.0), Vector2(-32.0, 40.0)], LIGHT)
		Look.DROUGHT:
			draw_circle(Vector2.ZERO, 20.0, LIGHT)
			for i: int in 8:
				var way: Vector2 = Vector2.UP.rotated(TAU / 8.0 * i)
				draw_line(way * 28.0, way * 42.0, LIGHT, 7.0)
		Look.HARVEST:
			# 밀 이삭
			draw_line(Vector2(0.0, 44.0), Vector2(0.0, -14.0), LIGHT, 6.0)
			draw_colored_polygon([Vector2(0.0, -10.0), Vector2(-9.0, -28.0), Vector2(0.0, -46.0), Vector2(9.0, -28.0)], LIGHT)
			for i: int in 3:
				for side: float in [-1.0, 1.0]:
					var stem: Vector2 = Vector2(0.0, 22.0 - i * 17.0)
					draw_colored_polygon([stem, stem + Vector2(8.0 * side, -18.0), stem + Vector2(28.0 * side, -24.0), stem + Vector2(20.0 * side, -5.0)], LIGHT)
		Look.RATS:
			# 옆에서 본 쥐
			draw_polyline([Vector2(-24.0, 20.0), Vector2(-42.0, 16.0), Vector2(-44.0, -4.0), Vector2(-32.0, -14.0)], LIGHT, 5.0)
			draw_colored_polygon([Vector2(-28.0, 24.0), Vector2(-28.0, 4.0), Vector2(-14.0, -12.0), Vector2(8.0, -14.0), Vector2(24.0, -6.0), Vector2(44.0, 16.0), Vector2(38.0, 24.0)], LIGHT)
			draw_circle(Vector2(10.0, -17.0), 11.0, LIGHT)
			draw_circle(Vector2(10.0, -17.0), 5.0, COLORS[look])
			draw_circle(Vector2(26.0, 6.0), 4.5, COLORS[look])
			for x: float in [-16.0, 18.0]:
				draw_line(Vector2(x, 22.0), Vector2(x + 6.0, 34.0), LIGHT, 6.0)
		Look.THIEF:
			# 눈가리개를 쓴 얼굴
			draw_circle(Vector2(0.0, 2.0), 36.0, LIGHT)
			draw_rect(Rect2(-37.0, -14.0, 74.0, 22.0), COLORS[look])
			for side: float in [-1.0, 1.0]:
				draw_circle(Vector2(14.0 * side, -3.0), 6.5, LIGHT)
			draw_line(Vector2(-10.0, 22.0), Vector2(12.0, 18.0), COLORS[look], 5.0)
		Look.PEDDLER:
			# 막대 끝에 묶은 봇짐
			draw_line(Vector2(-40.0, 38.0), Vector2(34.0, -36.0), LIGHT, 7.0)
			draw_circle(Vector2(10.0, 8.0), 25.0, LIGHT)
			draw_colored_polygon([Vector2(10.0, -14.0), Vector2(-8.0, -32.0), Vector2(28.0, -32.0)], LIGHT)
			draw_line(Vector2(-3.0, -14.0), Vector2(23.0, -14.0), COLORS[look], 5.0)
		Look.INN:
			# 거품이 넘치는 술잔
			draw_arc(Vector2(20.0, 8.0), 17.0, -PI / 2.0, PI / 2.0, 12, LIGHT, 8.0)
			draw_rect(Rect2(-30.0, -18.0, 50.0, 56.0), LIGHT)
			for x: float in [-24.0, -5.0, 14.0]:
				draw_circle(Vector2(x, -22.0), 14.0, LIGHT)
			for x: float in [-17.0, 0.0]:
				draw_line(Vector2(x, 2.0), Vector2(x, 28.0), COLORS[look], 5.0)
		Look.PLAGUE:
			# 해골
			draw_circle(Vector2(0.0, -8.0), 32.0, LIGHT)
			draw_rect(Rect2(-17.0, 14.0, 34.0, 24.0), LIGHT)
			for side: float in [-1.0, 1.0]:
				draw_circle(Vector2(13.0 * side, -6.0), 9.0, COLORS[look])
			draw_line(Vector2(0.0, 22.0), Vector2(0.0, 38.0), COLORS[look], 4.0)
