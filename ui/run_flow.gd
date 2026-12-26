class_name RunFlow
extends CanvasLayer
## 준비(7일) → 배치 → 전투를 끝없이 잇는다. 왕의 건물이 함락되면 결과를 보여주고 처음부터 다시 한다.

const RULES: RunRules = preload("res://data/run_rules.tres")
const BATTLE: BattleConfig = preload("res://data/battle.tres")

@export var placement: Placement
@export var battle_view: BattleView
@export var camera: BattlefieldCamera

@export_group("화면")
@export var wave_label: Label
@export var keep_bar: ProgressBar
@export var record_label: Label
@export var prep_panel: Control
@export var day_label: Label
@export var jobs_label: Label
@export var end_day_button: Button
@export var over_panel: Control
@export var over_label: Label
@export var restart_button: Button

var state: RunState
var record: BestRecord = BestRecord.new()


func _ready() -> void:
	placement.battle_started.connect(_on_battle_started)
	battle_view.closed.connect(_on_battle_closed)
	restart_button.pressed.connect(start_run)
	end_day_button.pressed.connect(_on_day_ended)
	keep_bar.max_value = BATTLE.keep_max_hp
	start_run()


func _process(_delta: float) -> void:
	keep_bar.value = battle_view.sim.keep_hp if battle_view.visible else state.keep_hp


func start_run() -> void:
	state = RunState.new(RULES, BATTLE.keep_max_hp)
	_open_prep(state.start_units())


func _on_battle_started(zones: Array[Zone], wave: WaveData) -> void:
	# 왕의 건물 쪽을 보다가 시작해도 싸움이 보이게 한다
	camera.look_at_wall()
	battle_view.start(zones, wave, randi(), state.keep_hp)


func _on_battle_closed() -> void:
	if battle_view.sim.result == Combat.Result.WIN:
		_next_wave()
	else:
		_show_over()


## 살아남은 유닛은 자리를 지키고, 새 유닛은 대기 목록으로 온다.
func _next_wave() -> void:
	state.clear_wave(battle_view.sim.keep_hp)
	var board: PlacementBoard = placement.board
	var left: Array[Array] = RunState.survivors(board.zones, battle_view.placed_alive())
	_open_prep(board.waiting + state.reinforcements())
	for i: int in left.size():
		board.zones[i].units.assign(left[i])
	board.changed.emit()


## 준비 첫날. 배치판은 미리 채워 두고, 화면은 준비가 끝나면 연다.
func _open_prep(waiting: Array[UnitData]) -> void:
	over_panel.hide()
	state.begin_prep()
	placement.setup(waiting, state.wave)
	placement.close()
	prep_panel.show()
	_show_day()
	wave_label.text = "웨이브 %d" % state.wave_number
	record_label.text = "최고 기록 %d" % record.waves


func _on_day_ended() -> void:
	state.end_day()
	if state.days_left() > 0:
		_show_day()
	else:
		prep_panel.hide()
		placement.open()


func _show_day() -> void:
	day_label.text = "%d일째  (웨이브까지 %d일)" % [state.day, state.days_left()]
	var lines: PackedStringArray = []
	for job: DayJob in state.jobs:
		lines.append("%s: %d일 남음" % [job.title, job.days_left])
	jobs_label.text = "하고 있는 일 없음" if lines.is_empty() else "\n".join(lines)


func _show_over() -> void:
	var is_new: bool = record.submit(state.cleared())
	var reason: String = "왕의 건물이 함락되었습니다" if battle_view.sim.keep_hp <= 0.0 else "시간 안에 막지 못했습니다"
	over_label.text = "%s\n막아 낸 웨이브: %d%s" % [reason, state.cleared(), "\n최고 기록!" if is_new else ""]
	record_label.text = "최고 기록 %d" % record.waves
	state.keep_hp = battle_view.sim.keep_hp
	over_panel.show()
