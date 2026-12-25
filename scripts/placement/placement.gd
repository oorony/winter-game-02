class_name Placement
extends Node2D
## 배치 화면. 유닛을 구역에 놓고 전투 시작을 누르면 battle_started로 결과를 넘긴다.

signal battle_started(zones: Array[Zone])

## 구역 크기. 유닛 네모 10칸 x 2칸과 같아야 한다
const ZONE_SIZE: Vector2 = Vector2(480.0, 80.0)
## 성벽 위 구역 사이의 간격
const ZONE_GAP: float = 40.0
## 성문 앞 구역이 성벽에서 떨어진 거리 (가운데끼리)
const GATE_DISTANCE: float = 160.0

@export var zone_layer: Node2D
@export var waiting_list: WaitingList
@export var wave_label: Label
@export var hint_label: Label
@export var start_button: Button

var board: PlacementBoard = PlacementBoard.new()


func _ready() -> void:
	board.zones = _make_zones()
	var titles: Array[String] = ["성벽 왼쪽", "성벽 가운데", "성벽 오른쪽", "성문 앞"]
	for i: int in board.zones.size():
		var view: ZoneView = ZoneView.new(board, board.zones[i], titles[i])
		view.hint_changed.connect(hint_label.set_text)
		zone_layer.add_child(view)
	waiting_list.show_board(board)
	board.changed.connect(_on_board_changed)
	start_button.pressed.connect(_on_start_pressed)
	setup(SampleBattle.roster(), SampleBattle.wave())


## 배치를 비우고 새 유닛과 웨이브로 시작한다.
func setup(units: Array[UnitData], wave: WaveData) -> void:
	for zone: Zone in board.zones:
		zone.units.clear()
	board.waiting = units.duplicate()
	wave_label.text = wave_text(wave)
	board.changed.emit()


## 같은 적이 여러 번 나뉘어 나와도 하나로 합쳐서 보여준다.
static func wave_text(wave: WaveData) -> String:
	var counts: Dictionary[String, int] = {}
	for entry: WaveEntry in wave.entries:
		counts[entry.enemy.display_name] = counts.get(entry.enemy.display_name, 0) + entry.count
	var parts: PackedStringArray = []
	for enemy: String in counts:
		parts.append("%s %d" % [enemy, counts[enemy]])
	return "이번 웨이브: " + ", ".join(parts)


func _make_zones() -> Array[Zone]:
	var zones: Array[Zone] = []
	for i: int in [-1, 0, 1]:
		var x: float = Field.SIZE.x / 2.0 + (ZONE_SIZE.x + ZONE_GAP) * i
		zones.append(_make_zone(Combat.ZoneKind.WALL, Vector2(x, Field.WALL_Y)))
	zones.append(_make_zone(Combat.ZoneKind.GATE, Vector2(Field.GATE_X, Field.WALL_Y - GATE_DISTANCE)))
	return zones


func _make_zone(kind: Combat.ZoneKind, center: Vector2) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	zone.rect = Rect2(center - ZONE_SIZE / 2.0, ZONE_SIZE)
	return zone


func _on_board_changed() -> void:
	hint_label.text = ""
	# 놓을 유닛이 있는데 하나도 안 놓았으면 실수로 시작하지 않게 막는다
	start_button.disabled = board.placed_count() == 0 and not board.waiting.is_empty()


func _on_start_pressed() -> void:
	# 전투 보기(이슈 #6)가 이어지면 이 안내는 지운다
	hint_label.text = "배치 완료! 전투 화면은 아직 준비 중입니다"
	battle_started.emit(board.zones)
