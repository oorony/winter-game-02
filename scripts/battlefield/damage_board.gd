class_name DamageBoard
extends Control
## 전투 화면 오른쪽 아래의 막대. 성벽과 싸우는 곳을 가리지 않게 아래에서 위로 늘어난다. 우리 유닛이 준 피해나 막은 피해를 많은 순서로 보여준다. 누르면 둘을 바꿔 본다.
## 병사는 병종마다 하나로 묶고, 정예는 한 명씩 보여준다. 쓰러진 유닛도 센다.
## 방어시설은 종류마다 한 줄이고, 거기 탄 병사의 것도 시설의 줄에 넣는다.

const FONT_SIZE: int = 16
const TITLE_HEIGHT: float = 38.0
const ROW_HEIGHT: float = 36.0
const PADDING: float = 12.0
const BAR_HEIGHT: float = 6.0
const SWATCH: float = 24.0
const BACK_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const DEALT_COLOR: Color = Color("ff8a4d")
const BLOCKED_COLOR: Color = Color("6fb4ff")
const FALLEN_COLOR: Color = Color(1.0, 1.0, 1.0, 0.5)

## 이보다 많으면 아래는 보여주지 않는다
@export var max_rows: int = 7

var shows_blocked: bool = false
## 줄 하나: {"unit": UnitData, "count": 모두 몇 명, "alive": 살아 있는 수, "amount": float}
var rows: Array[Dictionary] = []


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		shows_blocked = not shows_blocked
		_sort()


## units: 전투를 시작할 때 있던 우리 유닛 모두. defenses: 세워 둔 방어시설. posts: 탄 병사 -> 그 시설
func show_units(units: Array[BattleUnit], defenses: Array[BattleUnit] = [], posts: Dictionary[BattleUnit, BattleUnit] = {}) -> void:
	rows = rows_of(units, defenses, posts)
	_sort()


## 막대에 넣을 줄. 같은 병종의 병사는 합친다.
static func rows_of(units: Array[BattleUnit], defenses: Array[BattleUnit] = [], posts: Dictionary[BattleUnit, BattleUnit] = {}) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var by_kind: Dictionary[StringName, Dictionary] = {}
	for unit: BattleUnit in units + defenses:
		if unit in posts:
			continue
		var row: Dictionary = {} if unit.data.is_elite else by_kind.get(unit.data.id, {})
		if row.is_empty():
			row = {"unit": unit.data, "count": 0, "alive": 0, "dealt": 0.0, "blocked": 0.0}
			found.append(row)
			if not unit.data.is_elite:
				by_kind[unit.data.id] = row
		row["count"] += 1
		row["alive"] += 1 if unit.hp > 0.0 else 0
		row["dealt"] += unit.damage_dealt
		row["blocked"] += unit.damage_blocked
	for crew: BattleUnit in posts:
		var row: Dictionary = by_kind[posts[crew].data.id]
		row["dealt"] += crew.damage_dealt
		row["blocked"] += crew.damage_blocked
	return found


func amount_of(row: Dictionary) -> float:
	return row["blocked"] if shows_blocked else row["dealt"]


func _sort() -> void:
	# 같으면 배치한 순서를 지켜서, 줄이 이유 없이 자리를 바꾸지 않게 한다
	var order: Array[Dictionary] = rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var more: float = amount_of(a) - amount_of(b)
		return order.find(a) < order.find(b) if is_zero_approx(more) else more > 0.0)
	offset_top = offset_bottom - (TITLE_HEIGHT + ROW_HEIGHT * mini(rows.size(), max_rows) + PADDING)
	visible = not rows.is_empty()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK_COLOR)
	var color: Color = BLOCKED_COLOR if shows_blocked else DEALT_COLOR
	_write("막은 피해" if shows_blocked else "준 피해", PADDING, 0.0, TITLE_HEIGHT, color)
	# 누르면 바뀐다는 것을 알 수 있게, 지금 보는 쪽만 색이 있는 네모 두 개를 둔다
	for i: int in 2:
		var is_on: bool = (i == 1) == shows_blocked
		draw_rect(Rect2(size.x - PADDING - 16.0 * (2 - i), TITLE_HEIGHT / 2.0 - 5.0, 10.0, 10.0), color if is_on else Color(1.0, 1.0, 1.0, 0.3))
	var most: float = 0.0 if rows.is_empty() else amount_of(rows[0])
	for i: int in mini(rows.size(), max_rows):
		_draw_row(rows[i], TITLE_HEIGHT + ROW_HEIGHT * i, most, color)


func _draw_row(row: Dictionary, top: float, most: float, color: Color) -> void:
	var unit: UnitData = row["unit"]
	var ink: Color = Color.WHITE if row["alive"] > 0 else FALLEN_COLOR
	var left: float = PADDING + SWATCH + 8.0
	draw_rect(Rect2(PADDING, top + 4.0, SWATCH, SWATCH), unit.color if row["alive"] > 0 else unit.color.darkened(0.6))
	draw_rect(Rect2(PADDING, top + 4.0, SWATCH, SWATCH), Color.WHITE if unit.is_elite else Color.BLACK, false, 2.0)
	_write(unit.display_name if unit.is_elite else "%s %d" % [unit.display_name, row["count"]], left, top, ROW_HEIGHT - BAR_HEIGHT - 2.0, ink)
	var number: String = str(roundi(amount_of(row)))
	_write(number, size.x - PADDING - _font().get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x, top, ROW_HEIGHT - BAR_HEIGHT - 2.0, ink)
	var bar: Rect2 = Rect2(left, top + ROW_HEIGHT - BAR_HEIGHT - 2.0, size.x - PADDING - left, BAR_HEIGHT)
	draw_rect(bar, Color(1.0, 1.0, 1.0, 0.12))
	if most > 0.0:
		bar.size.x *= amount_of(row) / most
		draw_rect(bar, color)


func _write(text: String, left: float, top: float, height: float, color: Color) -> void:
	draw_string(_font(), Vector2(left, top + height / 2.0 + FONT_SIZE / 2.0 - 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


func _font() -> Font:
	return get_theme_default_font()
