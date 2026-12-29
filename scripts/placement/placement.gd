class_name Placement
extends Node2D
## 배치 화면. 유닛을 칸마다 놓고 전투 시작을 누르면 battle_started로 결과를 넘긴다.

signal battle_started(zones: Array[Zone], wave: WaveData)
## 준비 중에 배치를 정해 두고 돌아가기를 눌렀다
signal planned

## 구역의 높이. 자리가 두 줄이라 UnitChip 두 개 높이와 같다
const ZONE_HEIGHT: float = 80.0
## 성벽 앞 구역이 성벽에서 떨어진 거리 (가운데끼리)
const GATE_DISTANCE: float = 160.0
## 왕의 건물 앞 구역이 왕의 건물에서 떨어진 거리 (가운데끼리). 건물 그림에 가려지지 않고, 원거리도 성벽 너머를 못 쏘는 곳에 둔다
const KEEP_DISTANCE: float = 520.0
## 놓지 못한 이유를 손을 뗀 뒤에도 보여주는 시간 (초)
const HINT_TIME: float = 2.0

@export var ui: CanvasLayer
@export var zone_layer: Node2D
@export var waiting_list: WaitingList
@export var wave_label: Label
@export var hint_label: Label
@export var start_button: Button
@export var fill_button: Button

var board: PlacementBoard = PlacementBoard.new()

var _wave: WaveData
## 지금 성벽. 부서진 칸을 보고 배치할 수 있게 그린다
var _wall: BattleWall
## 준비 중이라 아직 전투를 시작할 수 없는지
var _is_planning: bool = false
## 손을 뗀 뒤 안내를 지우는 타이머. 다시 끌기 시작하면 멈춘다
var _hint_timer: Timer = Timer.new()


func _ready() -> void:
	_hint_timer.one_shot = true
	_hint_timer.timeout.connect(hint_label.set_text.bind(""))
	add_child(_hint_timer)
	board.zones = _make_zones()
	for i: int in board.zones.size():
		var view: ZoneView = ZoneView.new(board, board.zones[i], _title_of(i))
		view.hint_changed.connect(hint_label.set_text)
		zone_layer.add_child(view)
	waiting_list.show_board(board)
	board.changed.connect(_on_board_changed)
	start_button.pressed.connect(_on_start_pressed)
	fill_button.pressed.connect(board.fill)
	setup(SampleBattle.roster(), SampleBattle.wave())
	# 이 화면만 따로 열었을 때는 적을 그대로 보여준다
	show_news(wave_text(_wave))


func _draw() -> void:
	if _wall != null:
		WallMarks.draw(self, _wall)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_hint_timer.stop()
	elif what == NOTIFICATION_DRAG_END:
		_hint_timer.start(HINT_TIME)


## 배치 화면을 다시 연다. 놓아 둔 유닛은 그대로고, 그동안 바뀐 체력과 레벨을 새로 그린다.
## is_planning: 준비 중에 배치만 정한다. 전투 시작 대신 돌아가기 버튼이 된다.
func open(is_planning: bool = false) -> void:
	_is_planning = is_planning
	start_button.text = "돌아가기" if is_planning else "전투 시작"
	board.forget_pick()
	board.changed.emit()
	_set_open(true)


## 놓아 둔 유닛은 그대로 두고 화면만 닫는다.
func close() -> void:
	_set_open(false)


## 배치를 비우고 새 유닛과 웨이브로 시작한다.
func setup(units: Array[UnitData], wave: WaveData) -> void:
	show_wave(wave)
	board.reset(units)


## 다음에 올 적을 정한다. 배치는 그대로다.
func show_wave(wave: WaveData) -> void:
	_wave = wave


func show_wall(wall: BattleWall) -> void:
	_wall = wall
	queue_redraw()


## 적에 대해 아는 것을 적는다. 게임에서는 정찰로 알아낸 것만 보여준다.
func show_news(text: String) -> void:
	wave_label.text = text


## 같은 적이 여러 번 나뉘어 나와도 하나로 합쳐서 보여준다.
static func wave_text(wave: WaveData) -> String:
	var counts: Dictionary[String, int] = {}
	for entry: WaveEntry in wave.entries:
		counts[entry.enemy.display_name] = counts.get(entry.enemy.display_name, 0) + entry.count
	var parts: PackedStringArray = []
	for enemy: String in counts:
		parts.append("%s %d" % [enemy, counts[enemy]])
	return "이번 웨이브: " + ", ".join(parts)


## 성벽 위 11칸(왼쪽부터), 성벽 앞, 왕의 건물 앞 순서
func _make_zones() -> Array[Zone]:
	var zones: Array[Zone] = []
	for cell: int in Field.WALL_CELLS:
		var center: Vector2 = Vector2(Field.wall_cell_width() * (cell + 0.5), Field.WALL_Y)
		zones.append(_make_zone(Combat.ZoneKind.WALL, center, Field.wall_cell_width()))
	zones.append(_make_zone(Combat.ZoneKind.GATE, Vector2(Field.GATE_X, Field.WALL_Y - GATE_DISTANCE)))
	zones.append(_make_zone(Combat.ZoneKind.KEEP, Field.KEEP - Vector2(0.0, KEEP_DISTANCE)))
	return zones


## width가 0이면 유닛이 빈틈없이 서는 폭으로 만든다.
func _make_zone(kind: Combat.ZoneKind, center: Vector2, width: float = 0.0) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	var zone_size: Vector2 = Vector2(width if width > 0.0 else zone.columns() * UnitChip.SLOT_SIZE.x, ZONE_HEIGHT)
	zone.rect = Rect2(center - zone_size / 2.0, zone_size)
	return zone


func _title_of(index: int) -> String:
	match board.zones[index].kind:
		Combat.ZoneKind.GATE:
			return "성벽 앞"
		Combat.ZoneKind.KEEP:
			return "왕의 건물 앞"
	return "성문" if Field.is_gate_cell(index) else "성벽"


func _on_board_changed() -> void:
	hint_label.text = ""
	fill_button.disabled = board.waiting.is_empty()
	# 놓을 유닛이 있는데 하나도 안 놓았으면 실수로 시작하지 않게 막는다
	start_button.disabled = not _is_planning and board.placed_count() == 0 and not board.waiting.is_empty()


func _on_start_pressed() -> void:
	_set_open(false)
	if _is_planning:
		planned.emit()
		return
	battle_started.emit(board.zones, _wave)


func _set_open(is_open: bool) -> void:
	visible = is_open
	ui.visible = is_open
