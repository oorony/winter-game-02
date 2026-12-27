class_name Town
extends Control
## 위에서 내려다본 마을. 건물을 눌러 사람을 배정한다. 왕의 건물을 누르면 집무실로 돌아가라고 알린다.

signal castle_opened
## 건설소에서 수리와 건설을 고르려고 할 때
signal builders_opened
signal training_opened

@export var ground_color: Color = Color("47583a")
@export var road_color: Color = Color("8a7a5c")
@export var wall_color: Color = Color("9a9ca6")
@export var gate_color: Color = Color("86644a")

@export_group("화면")
@export var fields: FieldMap
@export var castle: TownBuilding
@export var places: Array[TownBuilding] = []
@export var farmers_label: Label
@export var name_label: Label
@export var work_label: Label
## 사람을 보내고 빼는 버튼 묶음
@export var crew: Container
@export var count_label: Label
@export var add_button: Button
@export var remove_button: Button
@export var job_button: Button

var _builders: Builders
var _buildings: Buildings
var _ground: TrainingGround
var _soldiers: int = 0
var _picked: Buildings.Kind = Buildings.Kind.TRAINING


func _ready() -> void:
	castle.pressed.connect(castle_opened.emit)
	for place: TownBuilding in places:
		place.pressed.connect(_pick.bind(place.kind))
	add_button.pressed.connect(func() -> void: _buildings.add(_picked))
	remove_button.pressed.connect(func() -> void: _buildings.remove(_picked))
	job_button.pressed.connect(func() -> void: (training_opened if _picked == Buildings.Kind.TRAINING else builders_opened).emit())
	resized.connect(queue_redraw)
	# 이 씬만 따로 열었을 때 볼 예시
	if get_tree().current_scene == self:
		show_town(Builders.new(Buildings.new(Village.new(load("res://data/village_rules.tres"))), []), 12)


## 병사 수가 바뀌거나, 다시 시작해 마을이 바뀌면 다시 부른다.
func show_town(builders: Builders, soldiers: int, ground: TrainingGround = null) -> void:
	_ground = ground
	_soldiers = soldiers
	_builders = builders
	if _buildings != builders.buildings:
		if _buildings != null:
			_buildings.village.changed.disconnect(_refresh)
		_buildings = builders.buildings
		_buildings.village.changed.connect(_refresh)
	_refresh()


func _pick(kind: Buildings.Kind) -> void:
	_picked = kind
	_refresh()


func _refresh() -> void:
	var village: Village = _buildings.village
	var room: int = village.rules.workers_per_building
	for place: TownBuilding in places:
		var is_open: bool = _buildings.is_open(place.kind)
		place.disabled = not is_open
		place.is_lot = not _buildings.is_built(place.kind)
		if place.is_lot:
			place.note = "짓는 중" if place.kind in _builders.building else "빈터"
		else:
			place.note = "준비 중"
		if place.kind == Buildings.Kind.TRAINING:
			place.show_workers(0 if _ground == null else _ground.teachers.size(), 0 if _ground == null else _ground.rules.max_teachers, place.kind == _picked)
		else:
			place.show_workers(_buildings.workers_at(place.kind), room if is_open else 0, place.kind == _picked)
	fields.show_village(village)
	farmers_label.text = "농사짓는 사람 %d명   식량 %d (오늘 %+d)" % [village.farmers(), village.food, village.harvest() - village.meals(_soldiers)]
	name_label.text = Buildings.NAMES[_picked]
	var is_crewed: bool = _picked in Buildings.CREWED
	work_label.text = ("사람을 배정하면: %s" if is_crewed else "%s") % Buildings.WORK[_picked]
	crew.visible = is_crewed
	count_label.text = "%d / %d명" % [_buildings.workers_at(_picked), room]
	add_button.disabled = not _buildings.can_add(_picked)
	var is_builder: bool = _picked == Buildings.Kind.BUILDER
	# 일하는 중인 사람은 뺄 수 없다
	remove_button.disabled = _buildings.workers_at(_picked) == 0 or (is_builder and _builders.idle() <= 0)
	job_button.visible = is_builder or _picked == Buildings.Kind.TRAINING
	job_button.text = "수리와 건설" if is_builder else "훈련하기"


## 땅, 길, 성벽. 전장 화면처럼 성벽이 위쪽이고 성문이 가운데다.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), ground_color)
	var middle: float = size.x / 2.0
	draw_rect(Rect2(middle - 24.0, 90.0, 48.0, 420.0), road_color)
	draw_rect(Rect2(middle - 400.0, 290.0, 800.0, 36.0), road_color)
	draw_rect(Rect2(0.0, 56.0, size.x, 40.0), wall_color)
	draw_rect(Rect2(0.0, 56.0, size.x, 40.0), wall_color.darkened(0.4), false, 3.0)
	draw_rect(Rect2(middle - 70.0, 52.0, 140.0, 48.0), gate_color)
	draw_rect(Rect2(middle - 70.0, 52.0, 140.0, 48.0), gate_color.darkened(0.4), false, 3.0)
