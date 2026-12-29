class_name Town
extends Control
## 위에서 내려다본 마을. 건물, 빈터, 다친 성벽을 누르면 신호만 보낸다. 전장처럼 화면 끝, WASD·방향키, 휠로 둘러본다.

## 왕의 건물. 집무실로 돌아간다
signal castle_opened
signal building_opened(kind: Buildings.Kind)
## 아직 짓지 않은 빈터
signal lot_opened(plan: BuildPlan)
signal wall_opened(cell: int)

## 마을 전체의 크기. 화면보다 넓고 길다
const AREA: Vector2 = Vector2(2720.0, 3640.0)
## 그림의 도트 한 칸이 1배에서 차지하는 픽셀 (docs/art.md)
const DOT: float = 2.0
## 도트가 깨지지 않는 배율. 휠은 이 가운데에서만 멈춘다
const ZOOMS: Array[float] = [0.5, 1.0, 1.5, 2.0]

## 연구소 아래에 점으로 그리는 마법사의 최대 수
const MOST_DOTS: int = 8

@export var pan_speed: float = 900.0
@export var edge_size: float = 50.0
## 화면 왼쪽과 오른쪽 끝의 폭 (px)
@export var side_edge_size: float = 16.0
## 휠로 배율이 바뀌는 데 걸리는 시간(초)
@export var zoom_time: float = 0.12
## 하루가 지나 마을이 밝아지는 시간(초)
@export var morning_time: float = 0.4
## 할 일이 있는 곳으로 옮겨 갈 때의 배율(ZOOMS 가운데 하나)과 걸리는 시간(초)
@export var close_zoom: float = 1.5
@export var glide_time: float = 0.35

@export_group("화면")
## 움직이고 확대되는 마을 땅. 건물과 밭이 모두 이 안에 있다
@export var ground: TownGround
@export var wall: TownWall
@export var fields: FieldMap
@export var shadows: TownArt
## 주택, 나무, 건물, 농부
@export var things: TownArt
@export var towers: TownArt
@export var castle: TownBuilding
@export var places: Array[TownBuilding] = []

## 창이 떠 있는 동안 화면이 움직이지 않게 한다
var is_still: bool = false
var _builders: Builders
var _buildings: Buildings
var _sites: Worksites
var _training: TrainingGround
## 여관에서 첫 정예를 공짜로 데려올 수 있는지
var _is_inn_calling: bool = false
var _soldiers: int = 0
var _hospital: Hospital
## 연구하고 있는 마법사와 모든 마법사의 수
var _studying: int = 0
var _mages: int = 0
## 화면 가운데에 보이는 마을의 자리
var _center: Vector2 = Vector2.ZERO
## 지금 배율. 옮겨 가는 동안은 ZOOMS의 사이일 수 있다
var _zoom: float = 1.0
## 옮겨 가서 멈출 배율
var _goal_zoom: float = 1.0
## 휠로 고른 배율. 할 일을 보러 가며 확대한 것은 다음에 마을을 열 때 되돌린다
var _own_zoom: float = 1.0
var _glide: Tween
var _mouse_inside: bool = false
## 지금 그려 둔 것: 건물의 자리, 짓는 중인 건물, 밭마다의 농부 수
var _drawn: Array = []
## 지금 그려 둔 성벽 칸마다의 모습 (WallArt)
var _wall_looks: Array[StringName] = []


func _ready() -> void:
	castle.pressed.connect(castle_opened.emit)
	for place: TownBuilding in places:
		place.pressed.connect(_on_place_pressed.bind(place.kind))
	for place: TownBuilding in places + ([castle] as Array[TownBuilding]):
		place.mouse_entered.connect(_light.bind(place))
		place.mouse_exited.connect(_light.bind(null))
	var walls: Rect2 = TownLayout.to_rect(TownLayout.data["castle"]["rect"])
	castle.stand(Rect2(walls.position * DOT, walls.size * DOT))
	wall.cell_pressed.connect(wall_opened.emit)
	resized.connect(_fit)
	look_at_gate()
	# 이 씬만 따로 열었을 때 볼 예시
	if get_tree().current_scene == self:
		show_town(Builders.new(Buildings.new(Village.new(load("res://data/village_rules.tres"))), []), 12)


## 병사 수가 바뀌거나, 다시 시작해 마을이 바뀌면 다시 부른다.
func show_town(builders: Builders, soldiers: int, training: TrainingGround = null, is_inn_calling: bool = false, sites: Worksites = null, graves: int = 0, hospital: Hospital = null, studying: int = 0, mages: int = 0) -> void:
	_studying = studying
	_mages = mages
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


## 정면 성벽과 그 아래의 건물이 보이는 곳으로 간다. 휠로 확대한 정도는 그대로 둔다.
func look_at_gate() -> void:
	_goal_zoom = _own_zoom
	_stop_glide()
	_center = Vector2(AREA.x / 2.0, 1250.0)
	_fit()


## 마을의 이 자리로 부드럽게 옮겨 가며 확대한다.
func go_to(spot: Vector2) -> void:
	if _glide != null:
		_glide.kill()
	_goal_zoom = maxf(close_zoom, _lowest_zoom())
	var from: Vector2 = _center
	var from_zoom: float = _zoom
	_glide = create_tween().set_trans(Tween.TRANS_SINE)
	_glide.tween_method(func(step: float) -> void:
		_center = from.lerp(spot, step)
		_zoom = lerpf(from_zoom, _goal_zoom, step)
		_fit(), 0.0, 1.0, glide_time)


## 옮겨 가던 것을 멈춘다. 어중간한 배율로 남지 않게 멈출 배율로 맞춘다.
func _stop_glide() -> void:
	if _glide != null:
		_glide.kill()
	_zoom = _goal_zoom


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


## 마우스를 올린 건물을 밝게 그린다
func _light(place: TownBuilding) -> void:
	things.lit = &"" if place == null or place.disabled else _name_of(place.kind)


## 자리표(town_layout.json)에서 쓰는 이름
static func _name_of(kind: Buildings.Kind) -> StringName:
	return StringName(Buildings.Kind.find_key(kind).to_lower())


func _on_place_pressed(kind: Buildings.Kind) -> void:
	if _buildings.is_built(kind):
		building_opened.emit(kind)
	else:
		lot_opened.emit(_builders.plan_of(kind))


func _refresh() -> void:
	var village: Village = _buildings.village
	var spots: Dictionary[StringName, Vector2] = {}
	var sites: Array[StringName] = []
	for place: TownBuilding in places:
		place.is_lot = not _buildings.is_built(place.kind)
		place.is_site = place.is_lot and place.kind in _builders.building
		var building: StringName = _name_of(place.kind)
		var spot: Vector2 = TownLayout.slot(building)
		var body: Rect2 = TownLayout.land(building, spot)
		if place.is_site or not place.is_lot:
			spots[building] = spot
			body = TownArt.body_of(building, spot, place.is_site)
		if place.is_site:
			sites.append(building)
		place.stand(Rect2(body.position * DOT, body.size * DOT))
		if place.is_lot:
			place.disabled = place.is_site or place.kind in _buildings.locked or _builders.plan_of(place.kind) == null
			place.note = "짓는 중" if place.is_site else _buildings.locked.get(place.kind, "빈터")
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
	_show_towers()
	fields.show_village(village)
	_show_art(spots, sites)


## 옆의 성벽이 무너지면 망루도 부서진다. 바뀐 때에만 다시 그린다.
func _show_towers() -> void:
	var looks: Array[StringName] = WallArt.looks_of(_builders.keeper.wall)
	if looks != _wall_looks:
		_wall_looks = looks
		towers.show_things(TownArt.towers(looks))


## 자리나 농부 수가 바뀐 때에만 다시 그린다.
func _show_art(spots: Dictionary[StringName, Vector2], sites: Array[StringName]) -> void:
	var farmers: Array[int] = []
	for i: int in FieldMap.shown_count(_buildings.village):
		farmers.append(_buildings.village.farmers_in(i))
	var wanted: Array = [spots, sites, farmers]
	if wanted == _drawn:
		return
	_drawn = wanted
	var standing: Array[TownArt.Thing] = TownArt.gather(spots, sites, farmers)
	things.show_things(standing)
	shadows.show_things(standing)
	# 그림이 겹친 곳을 누르면 앞에 있는 건물이 눌리게 한다
	var buttons: Array[TownBuilding] = places + ([castle] as Array[TownBuilding])
	buttons.sort_custom(func(a: TownBuilding, b: TownBuilding) -> bool: return a.get_rect().end.y < b.get_rect().end.y)
	for button: TownBuilding in buttons:
		ground.move_child(button, -1)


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
		_step_zoom(get_local_mouse_position(), 1)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_step_zoom(get_local_mouse_position(), -1)


func _process(delta: float) -> void:
	if is_still or not is_visible_in_tree():
		return
	var direction: Vector2 = BattlefieldCamera.key_direction()
	if _mouse_inside:
		var mouse: Vector2 = get_local_mouse_position()
		direction += Vector2(BattlefieldCamera.edge_direction(mouse.x, size.x, side_edge_size), BattlefieldCamera.edge_direction(mouse.y, size.y, edge_size))
	direction = direction.limit_length(1.0)
	if direction != Vector2.ZERO:
		_stop_glide()
		_center += direction * pan_speed * delta / _zoom
		_fit()


## 마우스가 가리키던 곳을 그대로 두고 한 단계 확대하거나 줄인다.
func _step_zoom(mouse: Vector2, step: int) -> void:
	var levels: Array[float] = ZOOMS.filter(func(level: float) -> bool: return level > _lowest_zoom())
	levels.push_front(_lowest_zoom())
	var now: int = levels.find(_goal_zoom)
	_goal_zoom = levels[clampi(now + step, 0, levels.size() - 1)]
	_own_zoom = _goal_zoom
	if _glide != null:
		_glide.kill()
	_glide = create_tween()
	_glide.tween_method(func(zoom: float) -> void:
		_center = BattlefieldCamera.zoomed_position(_center, mouse - size / 2.0, _zoom, zoom)
		_zoom = zoom
		_fit(), _zoom, _goal_zoom, zoom_time)


## 마을 밖이 보이지 않는 가장 작은 배율. 화면이 아주 넓으면 ZOOMS의 다음 것을 쓴다
func _lowest_zoom() -> float:
	var needed: float = BattlefieldCamera.min_zoom_for(size, AREA)
	for level: float in ZOOMS:
		if level >= needed:
			return level
	return needed


func _fit() -> void:
	_goal_zoom = maxf(_goal_zoom, _lowest_zoom())
	_zoom = maxf(_zoom, _lowest_zoom())
	_center = BattlefieldCamera.clamp_to_field(_center, size / _zoom, AREA)
	ground.scale = Vector2.ONE * _zoom
	# 도트가 떨리지 않게 픽셀에 맞춘다
	ground.position = (size / 2.0 - _center * _zoom).round()
