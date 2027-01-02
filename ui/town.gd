class_name Town
extends Control
## 위에서 내려다본 마을. 건물과 다친 성벽을 누르면 신호만 보낸다. 다 지은 건물은 누른 채 끌어서 옮긴다. 전장처럼 화면 끝, WASD·방향키, 휠로 둘러본다.

## 왕의 건물. 집무실로 돌아간다
signal castle_opened
signal building_opened(kind: Buildings.Kind)
signal wall_opened(cell: int)
## 건물을 옮겼다
signal moved
## 새 건물을 놓을 자리를 정했다. 아직 짓기 시작하지 않았다
signal placed(plan: BuildPlan, at: Vector2)
## 1과 2로 켜는 보기
enum View { PLAIN, BUILDINGS, FIELDS }

## 건물을 들었거나 내려놓았다
signal carrying_changed(is_carrying: bool)

## 마을 전체의 크기. 화면보다 넓고 길다
const AREA: Vector2 = Vector2(2720.0, 3640.0)
## 그림의 도트 한 칸이 1배에서 차지하는 픽셀 (docs/art.md)
const DOT: float = 2.0
## 도트가 깨지지 않는 배율. 휠은 이 가운데에서만 멈춘다
const ZOOMS: Array[float] = [0.5, 1.0, 1.5, 2.0]

## 연구소 아래에 점으로 그리는 마법사의 최대 수
const MOST_DOTS: int = 8
## 마지막 밭의 아래로 이만큼까지 내려가서 본다 (마을의 px)
const FIELD_ROOM: float = 64.0
## 누른 채 이만큼 움직이면 건물이 들린다 (px). 그 전에 떼면 창이 열린다
const DRAG_START: float = 10.0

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
@export var carry: TownCarry
## 새 건물을 놓을 자리를 고르는 동안 다른 건물이 눌리지 않게 덮는다. 누른 것은 마을(_gui_input)로 넘어온다
@export var catcher: Control
@export var places: Array[TownBuilding] = []

## 지금 켠 보기
var view: View = View.PLAIN:
	set(value):
		view = value
		things.shows_buildings = view == View.BUILDINGS
		for back: CanvasItem in [ground, wall, fields, towers]:
			back.self_modulate = TownArt.DIM_COLOR if view == View.BUILDINGS else Color.WHITE
		fields.labels.visible = view == View.FIELDS
## 창이 떠 있는 동안 화면이 움직이지 않게 한다
var is_still: bool = false
var _plan: TownPlan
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
## 화면이 내려갈 수 있는 아래쪽 끝 (마을의 px)
var _bottom: float = AREA.y
## 휠로 고른 배율. 할 일을 보러 가며 확대한 것은 다음에 마을을 열 때 되돌린다
var _own_zoom: float = 1.0
var _glide: Tween
## _glide가 휠로 확대하는 것인지. 아니면 자리로 옮겨 가는 것이다
var _is_wheeling: bool = false
var _mouse_inside: bool = false
## 마우스의 자리 (화면 px)
var _mouse: Vector2 = Vector2.ZERO
## 누르고 있는 건물과 누른 자리. 없으면 null
var _held: TownBuilding
var _held_at: Vector2 = Vector2.ZERO
## 놓을 자리를 고르고 있는 새 건물. 없으면 null
var _new_plan: BuildPlan
var _carried_kind: Buildings.Kind = Buildings.Kind.CASTLE
## 마우스에서 건물 땅의 왼쪽 위까지 (도트)
var _grip: Vector2 = Vector2.ZERO
## 서 있는 건물의 자리와, 그 가운데 짓는 중인 것. 전장도 이것을 보고 그린다
var spots: Dictionary[StringName, Vector2] = {}
var sites: Array[StringName] = []
## 지금 그려 둔 것: 건물의 자리, 짓는 중인 건물, 밭마다의 농부 수
var _drawn: Array = []
## 지금 그려 둔 성벽 칸마다의 모습 (WallArt)
var _wall_looks: Array[StringName] = []


func _ready() -> void:
	castle.pressed.connect(castle_opened.emit)
	for place: TownBuilding in places:
		place.pressed.connect(building_opened.emit.bind(place.kind))
		place.button_down.connect(_hold.bind(place))
	for place: TownBuilding in places + ([castle] as Array[TownBuilding]):
		place.mouse_entered.connect(_light.bind(place))
		place.mouse_exited.connect(_light.bind(null))
	var walls: Rect2 = TownLayout.to_rect(TownLayout.data["castle"]["rect"])
	castle.stand(Rect2(walls.position * DOT, walls.size * DOT))
	wall.cell_pressed.connect(wall_opened.emit)
	resized.connect(_fit)
	view = View.PLAIN
	look_at_gate()
	# 이 씬만 따로 열었을 때 볼 예시
	if get_tree().current_scene == self:
		show_town(TownPlan.new(Builders.new(Buildings.new(Village.new(load("res://data/village_rules.tres"))), [])), 12)


## 병사 수가 바뀌거나, 다시 시작해 마을이 바뀌면 다시 부른다.
func show_town(plan: TownPlan, soldiers: int, training: TrainingGround = null, is_inn_calling: bool = false, sites: Worksites = null, graves: int = 0, hospital: Hospital = null, studying: int = 0, mages: int = 0) -> void:
	_studying = studying
	_mages = mages
	_hospital = hospital
	for place: TownBuilding in places:
		place.graves = graves
	_sites = sites
	_is_inn_calling = is_inn_calling
	_training = training
	_soldiers = soldiers
	if _plan != plan:
		put_back()
	_plan = plan
	_builders = plan.builders
	if _buildings != _builders.buildings:
		if _buildings != null:
			_buildings.village.changed.disconnect(_refresh)
		_buildings = _builders.buildings
		_buildings.village.changed.connect(_refresh)
	_refresh()


## 정면 성벽과 그 아래의 건물이 보이는 곳으로 간다. 휠로 확대한 정도는 그대로 둔다.
func look_at_gate() -> void:
	_goal_zoom = _own_zoom
	_stop_glide()
	_center = Vector2(AREA.x / 2.0, 1250.0)
	_fit()


## 지금 있는 밭이 화면에 하나도 안 보이면 밭으로 간다. 배율은 그대로 둔다.
func go_to_fields() -> void:
	var top: float = FieldMap.place_of(0).position.y
	if on_screen(Vector2(0.0, top)).y > size.y - 200.0:
		go_to(Vector2(_center.x, top + size.y / 4.0 / _zoom), _zoom)


## 마을의 이 자리로 부드럽게 옮겨 가며 확대한다. zoom: 멈출 배율. 0이면 close_zoom
func go_to(spot: Vector2, zoom: float = 0.0) -> void:
	if _glide != null:
		_glide.kill()
	_is_wheeling = false
	_goal_zoom = maxf(zoom if zoom > 0.0 else close_zoom, _lowest_zoom())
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


## 마우스를 올린 건물을 밝게 그린다. 들고 있는 동안에는 다른 건물이 눌리지 않으므로 밝히지 않는다
func _light(place: TownBuilding) -> void:
	things.lit = &"" if place == null or place.disabled or carry.is_on() else TownPlan.name_of(place.kind)


func _hold(place: TownBuilding) -> void:
	_held = place
	_held_at = _mouse


## 새 건물을 들고 놓을 자리를 고른다. 한 번 누르면 placed가 나온다.
func start_placing(plan: BuildPlan) -> void:
	put_back()
	_new_plan = plan
	catcher.show()
	_pick_up(plan.kind, -TownLayout.land(TownPlan.name_of(plan.kind), Vector2.ZERO).size / 2.0)


func _pick_up(kind: Buildings.Kind, grip: Vector2) -> void:
	_carried_kind = kind
	_grip = grip
	carry.pick_up(TownPlan.name_of(kind))
	_light(null)
	_refresh()
	_aim()
	carrying_changed.emit(true)


## 들고 있는 건물이 마우스를 따라가고, 비킬 집이 흐려진다.
func _aim() -> void:
	var wanted: Vector2 = (_dot_at(_mouse) + _grip).round()
	if wanted == carry.wanted:
		return
	var target: Vector2 = _plan.nearest(_carried_kind, wanted)
	if target != carry.target:
		things.show_leaving(carry.building, target)
	carry.aim(wanted, target)


## 화면의 자리가 마을의 어느 도트인지
func _dot_at(spot: Vector2) -> Vector2:
	return (spot - ground.position) / _zoom / DOT


## 놓을 수 있는 자리면 놓는다. 끌던 건물은 못 놓으면 원래 자리로 돌아가고, 새 건물은 계속 들고 있는다.
func _drop() -> void:
	_aim()
	var plan: BuildPlan = _new_plan
	var at: Vector2 = carry.target
	if plan != null and not carry.can_drop():
		return
	var can_drop: bool = carry.can_drop()
	put_back()
	if plan != null:
		placed.emit(plan, at)
	elif can_drop and _plan.move(_carried_kind, at):
		moved.emit()


## 들고 있던 건물을 원래대로 돌린다. 아무것도 쓰지 않는다.
func put_back() -> void:
	_held = null
	_new_plan = null
	if not carry.is_on():
		return
	carry.put_down()
	catcher.hide()
	_refresh()
	carrying_changed.emit(false)


func _refresh() -> void:
	var village: Village = _buildings.village
	spots = _plan.spots.duplicate()
	sites = []
	for place: TownBuilding in places:
		var building: StringName = TownPlan.name_of(place.kind)
		place.visible = building in spots
		if not place.visible:
			continue
		var is_site: bool = place.kind in _builders.building
		var body: Rect2 = TownArt.building_at(building, spots[building], is_site).body
		if is_site:
			sites.append(building)
		place.stand(Rect2(body.position * DOT, body.size * DOT))
		# 들고 있는 동안에는 눌린 것이 풀려서, 놓을 때 창이 열리지 않는다
		var is_carried: bool = building == carry.building
		place.modulate.a = 0.0 if is_carried else 1.0
		place.disabled = is_carried or not _buildings.is_open(place.kind)
		place.note = "짓는 중" if is_site else "준비 중"
		place.is_calling = place.kind == Buildings.Kind.INN and _is_inn_calling
		if place.kind == Buildings.Kind.TRAINING and _training != null:
			place.show_workers(_training.places.size() - _training.free_places(), _training.places.size())
		elif place.kind == Buildings.Kind.HOSPITAL and _hospital != null and not is_site:
			place.show_workers(_hospital.patients.size(), _hospital.rules.beds)
		elif place.kind == Buildings.Kind.LAB and not is_site:
			place.show_workers(mini(_studying, MOST_DOTS), mini(_mages, MOST_DOTS))
		elif _sites != null and not is_site and place.kind in _sites.sites:
			place.show_workers(_sites.headcount(place.kind), _sites.seats())
		else:
			var skills: Dictionary[Buildings.Kind, Crafter.Skill] = {Buildings.Kind.BUILDER: Crafter.Skill.BUILD, Buildings.Kind.FORGE: Crafter.Skill.SMITH}
			var is_crewed: bool = place.kind in skills and not is_site
			place.show_workers(_builders.crew.at(skills[place.kind]).size() if is_crewed else 0, _builders.crew.seats(skills[place.kind]) if is_crewed else 0)
	wall.show_wall(_builders.keeper)
	_show_towers()
	fields.show_village(village)
	_show_art()
	_fit()


## 옆의 성벽이 무너지면 망루도 부서진다. 바뀐 때에만 다시 그린다.
func _show_towers() -> void:
	var looks: Array[StringName] = WallArt.looks_of(_builders.keeper.wall)
	if looks != _wall_looks:
		_wall_looks = looks
		towers.show_things(TownArt.towers(looks))


## 자리나 농부 수가 바뀐 때에만 다시 그린다.
func _show_art() -> void:
	var farmers: Array[int] = []
	for i: int in FieldMap.shown_count(_buildings.village):
		farmers.append(_buildings.village.farmers_in(i))
	# 들고 있는 건물의 원래 자리에는 집이 돌아온다
	var standing_spots: Dictionary[StringName, Vector2] = spots.duplicate()
	standing_spots.erase(carry.building)
	var wanted: Array = [standing_spots, sites, farmers]
	if wanted == _drawn:
		return
	_drawn = wanted
	var standing: Array[TownArt.Thing] = TownArt.gather(standing_spots, sites, farmers, FieldMap.bottom_of(farmers.size()))
	things.show_things(standing)
	shadows.show_things(standing)
	# 그림이 겹친 곳을 누르면 앞에 있는 건물이 눌리게 한다
	var buttons: Array[TownBuilding] = places + ([castle] as Array[TownBuilding])
	buttons.sort_custom(func(a: TownBuilding, b: TownBuilding) -> bool: return a.get_rect().end.y < b.get_rect().end.y)
	for button: TownBuilding in buttons:
		ground.move_child(button, -1)
	ground.move_child(carry, -1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_inside = false
	elif carry != null and _plan != null:
		# 손을 뗀 것을 놓칠 수 있으므로 끌던 것만 되돌린다
		var is_lost: bool = what == NOTIFICATION_APPLICATION_FOCUS_OUT and _new_plan == null
		if is_lost or (what == NOTIFICATION_VISIBILITY_CHANGED and not visible):
			put_back()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = (make_input_local(event) as InputEventMouse).position
	var button: InputEventMouseButton = event as InputEventMouseButton
	if event is InputEventMouseMotion:
		_mouse_inside = true
		if _held != null and not carry.is_on() and _mouse.distance_to(_held_at) > DRAG_START and _plan.can_move(_held.kind):
			_pick_up(_held.kind, _plan.spots[TownPlan.name_of(_held.kind)] - _dot_at(_held_at))
	elif button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		if _held != null and carry.is_on():
			_drop()
		_held = null
	elif carry.is_on() and (event.is_action_pressed(&"ui_cancel") or (button != null and button.button_index == MOUSE_BUTTON_RIGHT and button.pressed)):
		put_back()
		get_viewport().set_input_as_handled()


## 건물 위에서 굴린 휠도 여기로 넘어온다.
func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_step_zoom(get_local_mouse_position(), 1)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_step_zoom(get_local_mouse_position(), -1)
	elif button.button_index == MOUSE_BUTTON_LEFT and _new_plan != null:
		_drop()


func _process(delta: float) -> void:
	if is_still or not is_visible_in_tree():
		return
	var direction: Vector2 = BattlefieldCamera.key_direction()
	if _mouse_inside and not _is_on_button():
		var mouse: Vector2 = get_local_mouse_position()
		direction += Vector2(BattlefieldCamera.edge_direction(mouse.x, size.x, side_edge_size), BattlefieldCamera.edge_direction(mouse.y, size.y, edge_size))
	direction = direction.limit_length(1.0)
	if direction != Vector2.ZERO:
		# 휠로 확대하는 중에는 멈추지 않고 함께 움직인다. 멈추면 배율이 건너뛰고 마우스가 가리키던 곳을 놓친다
		if not _is_wheeling:
			_stop_glide()
		_center += direction * pan_speed * delta / _zoom
		_fit()
	if carry.is_on():
		_aim()


## 마우스가 화면에 떠 있는 버튼 위에 있는지. 버튼은 화면 가장자리에 있어서, 누르려고 할 때 화면이 밀리면 안 된다. 건물은 마을에 있는 것이라 세지 않는다.
func _is_on_button() -> bool:
	var over: Control = get_viewport().gui_get_hovered_control()
	return over is BaseButton and over is not TownBuilding


## 마우스가 가리키던 곳을 그대로 두고 한 단계 확대하거나 줄인다.
func _step_zoom(mouse: Vector2, step: int) -> void:
	_goal_zoom = BattlefieldCamera.next_zoom(_goal_zoom, step, size, _area())
	_own_zoom = _goal_zoom
	_is_wheeling = true
	if _glide != null:
		_glide.kill()
	_glide = create_tween()
	_glide.tween_method(func(zoom: float) -> void:
		_center = BattlefieldCamera.zoomed_position(_center, mouse - size / 2.0, _zoom, zoom)
		_zoom = zoom
		_fit(), _zoom, _goal_zoom, zoom_time)


## 마을 밖이 보이지 않는 가장 작은 배율
func _lowest_zoom() -> float:
	return BattlefieldCamera.lowest_zoom(size, _area())


## 지금 둘러볼 수 있는 곳. 지금 있는 밭까지만이다
func _area() -> Vector2:
	return Vector2(AREA.x, _bottom)


## 아래쪽 끝을 지금 있는 마지막 밭에 맞춘다. 밭이 줄었는데 그 아래를 보고 있으면, 화면이 튀지 않게 보이는 곳까지는 남겨 둔다.
func _fit_bottom() -> void:
	var wanted: float = AREA.y if _buildings == null else minf(FieldMap.bottom_of(FieldMap.shown_count(_buildings.village)) + FIELD_ROOM, AREA.y)
	_bottom = maxf(wanted, minf(_bottom, _center.y + size.y / 2.0 / _zoom))


func _fit() -> void:
	_fit_bottom()
	_goal_zoom = maxf(_goal_zoom, _lowest_zoom())
	_zoom = maxf(_zoom, _lowest_zoom())
	_center = BattlefieldCamera.clamp_to_field(_center, size / _zoom, _area())
	ground.scale = Vector2.ONE * _zoom
	# 도트가 떨리지 않게 픽셀에 맞춘다
	ground.position = (size / 2.0 - _center * _zoom).round()
