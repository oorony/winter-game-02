class_name Town
extends Control
## 위에서 내려다본 마을. 건물, 빈터, 다친 성벽을 누르면 신호만 보낸다. 전장처럼 화면 위아래 끝, WASD·방향키, 휠로 둘러본다.

## 왕의 건물. 집무실로 돌아간다
signal castle_opened
signal building_opened(kind: Buildings.Kind)
## 아직 짓지 않은 빈터
signal lot_opened(plan: BuildPlan)
signal wall_opened(cell: int)

## 마을 전체의 크기. 화면보다 아래로 길다
const AREA: Vector2 = Vector2(1280.0, 1440.0)

## 연구소 아래에 점으로 그리는 마법사의 최대 수
const MOST_DOTS: int = 8

@export var pan_speed: float = 900.0
@export var edge_size: float = 50.0
@export var zoom_step: float = 1.1
@export var max_zoom: float = 2.5
## 하루가 지나 마을이 밝아지는 시간(초)
@export var morning_time: float = 0.4
## 할 일이 있는 곳으로 옮겨 갈 때의 배율과 걸리는 시간(초)
@export var close_zoom: float = 1.7
@export var glide_time: float = 0.35

@export_group("화면")
## 움직이고 확대되는 마을 땅. 건물과 밭이 모두 이 안에 있다
@export var ground: TownGround
@export var wall: TownWall
@export var fields: FieldMap
@export var castle: TownBuilding
@export var places: Array[TownBuilding] = []
@export var resources: ResourceBar
## 며칠째인지와 하고 있는 일. 집무실과 같은 글을 보여준다
@export var notes_label: Label

## 창이 떠 있는 동안 화면이 움직이지 않게 한다
var is_still: bool = false
var _builders: Builders
var _buildings: Buildings
var _sites: Worksites
var _training: TrainingGround
## 여관에서 첫 정예를 공짜로 데려올 수 있는지
var _is_inn_calling: bool = false
var _soldiers: int = 0
var _census: Census
var _hospital: Hospital
## 연구하고 있는 마법사와 모든 마법사의 수
var _studying: int = 0
var _mages: int = 0
## 화면 가운데에 보이는 마을의 자리
var _center: Vector2 = Vector2.ZERO
## 고른 배율. 화면이 커지면 마을 밖이 보이지 않게 더 확대한다
var _zoom: float = 1.0
## 휠로 고른 배율. 할 일을 보러 가며 확대한 것은 다음에 마을을 열 때 되돌린다
var _own_zoom: float = 1.0
var _glide: Tween
var _mouse_inside: bool = false


func _ready() -> void:
	castle.pressed.connect(castle_opened.emit)
	for place: TownBuilding in places:
		place.pressed.connect(_on_place_pressed.bind(place.kind))
	wall.cell_pressed.connect(wall_opened.emit)
	resized.connect(_fit)
	look_at_gate()
	# 이 씬만 따로 열었을 때 볼 예시
	if get_tree().current_scene == self:
		show_town(Builders.new(Buildings.new(Village.new(load("res://data/village_rules.tres"))), []), 12)


## 병사 수가 바뀌거나, 다시 시작해 마을이 바뀌면 다시 부른다.
func show_town(builders: Builders, soldiers: int, training: TrainingGround = null, is_inn_calling: bool = false, sites: Worksites = null, graves: int = 0, census: Census = null, hospital: Hospital = null, studying: int = 0, mages: int = 0) -> void:
	_studying = studying
	_mages = mages
	_census = census
	_hospital = hospital
	for place: TownBuilding in places:
		place.graves = graves
	_sites = sites
	_is_inn_calling = is_inn_calling
	_training = training
	_soldiers = soldiers
	_builders = builders
	if _buildings != builders.buildings:
		if _buildings != null:
			_buildings.village.changed.disconnect(_refresh)
		_buildings = builders.buildings
		_buildings.village.changed.connect(_refresh)
	_refresh()


## 정면 성벽과 건물 두 줄이 아래쪽 재화 표시에 가리지 않게 보이는 곳으로 간다. 휠로 확대한 정도는 그대로 둔다.
func look_at_gate() -> void:
	_stop_glide()
	_zoom = _own_zoom
	_center = Vector2(AREA.x / 2.0, 440.0)
	_fit()


## 마을의 이 자리로 부드럽게 옮겨 가며 확대한다.
func go_to(spot: Vector2) -> void:
	_stop_glide()
	var from: Vector2 = _center
	var from_zoom: float = _zoom
	_glide = create_tween().set_trans(Tween.TRANS_SINE)
	_glide.tween_method(func(step: float) -> void:
		_center = from.lerp(spot, step)
		_zoom = lerpf(from_zoom, close_zoom, step)
		_fit(), 0.0, 1.0, glide_time)


func _stop_glide() -> void:
	if _glide != null:
		_glide.kill()


## 건물 지붕의 가운데 (마을의 자리)
func middle_of(kind: Buildings.Kind) -> Vector2:
	for place: TownBuilding in places + ([castle] as Array[TownBuilding]):
		if place.kind == kind:
			return place.position + Vector2(place.size.x, place.size.y - TownBuilding.LABEL_HEIGHT) / 2.0
	return AREA / 2.0


## 마을의 자리가 지금 화면의 어디에 보이는지
func on_screen(spot: Vector2) -> Vector2:
	return ground.position + spot * _zoom


## 밤이 지나 어둠에서 밝아진다.
func fade_in() -> void:
	modulate = Color.BLACK
	create_tween().tween_property(self, ^"modulate", Color.WHITE, morning_time)


func _on_place_pressed(kind: Buildings.Kind) -> void:
	if _buildings.is_built(kind):
		building_opened.emit(kind)
	else:
		lot_opened.emit(_builders.plan_of(kind))


func _refresh() -> void:
	var village: Village = _buildings.village
	for place: TownBuilding in places:
		place.is_lot = not _buildings.is_built(place.kind)
		if place.is_lot:
			var is_building: bool = place.kind in _builders.building
			place.disabled = is_building or place.kind in _buildings.locked or _builders.plan_of(place.kind) == null
			place.note = "짓는 중" if is_building else _buildings.locked.get(place.kind, "빈터")
		else:
			place.disabled = not _buildings.is_open(place.kind)
			place.note = "준비 중"
		place.is_calling = place.kind == Buildings.Kind.INN and _is_inn_calling
		if place.kind == Buildings.Kind.TRAINING and _training != null:
			place.show_workers(_training.teachers.size(), _training.rules.max_teachers)
		elif place.kind == Buildings.Kind.HOSPITAL and _hospital != null and not place.is_lot:
			place.show_workers(_hospital.patients.size(), _hospital.rules.beds)
		elif place.kind == Buildings.Kind.LAB and not place.is_lot:
			place.show_workers(mini(_studying, MOST_DOTS), mini(_mages, MOST_DOTS))
		elif _sites != null and not place.is_lot and place.kind in _sites.sites:
			place.show_workers(_sites.headcount(place.kind), _sites.seats())
		else:
			var skills: Dictionary[Buildings.Kind, Crafter.Skill] = {Buildings.Kind.BUILDER: Crafter.Skill.BUILD, Buildings.Kind.FORGE: Crafter.Skill.SMITH}
			var is_crewed: bool = place.kind in skills and not place.is_lot
			place.show_workers(_builders.crew.at(skills[place.kind]).size() if is_crewed else 0, _builders.crew.seats(skills[place.kind]) if is_crewed else 0)
	wall.show_wall(_builders.keeper)
	fields.show_village(village)
	resources.show_village(village, _soldiers, _census)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_inside = false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_inside = true


## 건물 위에서 굴린 휠도 여기로 넘어온다.
func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_zoom_at(get_local_mouse_position(), _zoom * zoom_step)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom_at(get_local_mouse_position(), _zoom / zoom_step)


func _process(delta: float) -> void:
	if is_still or not is_visible_in_tree():
		return
	var direction: Vector2 = BattlefieldCamera.key_direction()
	if _mouse_inside:
		direction.y += BattlefieldCamera.edge_direction(get_local_mouse_position().y, size.y, edge_size)
	direction = direction.limit_length(1.0)
	if direction != Vector2.ZERO:
		_stop_glide()
		_center += direction * pan_speed * delta / _zoom
		_fit()


func _zoom_at(mouse: Vector2, wanted: float) -> void:
	var lowest: float = BattlefieldCamera.min_zoom_for(size, AREA)
	var new_zoom: float = clampf(wanted, lowest, maxf(max_zoom, lowest))
	_center = BattlefieldCamera.zoomed_position(_center, mouse - size / 2.0, _zoom, new_zoom)
	_stop_glide()
	_zoom = new_zoom
	_own_zoom = new_zoom
	_fit()


func _fit() -> void:
	_zoom = maxf(_zoom, BattlefieldCamera.min_zoom_for(size, AREA))
	_center = BattlefieldCamera.clamp_to_field(_center, size / _zoom, AREA)
	ground.scale = Vector2.ONE * _zoom
	ground.position = size / 2.0 - _center * _zoom
