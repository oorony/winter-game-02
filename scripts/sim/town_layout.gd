class_name TownLayout
extends RefCounted
## 마을의 자리표(town_layout.json)와, 건물이 서면 어떤 집이 비키는지의 규칙. 화면은 없다.
## 단위는 모두 도트이고 마을의 왼쪽 위가 (0, 0)이다. 건물의 자리는 언제나 땅의 왼쪽 위로 나타낸다.
## spots: 서 있는 건물의 이름(forge, inn, ...)과 자리. 짓는 중인 것도 든다

const SHEET: JSON = preload("res://assets/art/town/town_layout.json")
## 건물의 땅과 이보다 많이 겹치는 집은 비킨다 (도트 x 도트)
const LAND_OVERLAP: float = 12.0
## 같은 동네의 건물 앞마당과 이보다 많이 겹치는 집은 비킨다
const FRONT_OVERLAP: float = 30.0
## 건물의 땅끼리는 이보다 멀어야 한다
const BUILDING_GAP: float = 2.0
## 놓을 수 없는 곳을 가리켰을 때, 가까운 자리를 찾는 거리와 간격
const SNAP_REACH: int = 90
const SNAP_STEP: int = 3

static var data: Dictionary = SHEET.data
static var _blocks: Array[PackedVector2Array] = _read_blocks()
## 동네를 감싸는 네모. 멀리 있는 동네를 빨리 거르는 데 쓴다
static var _block_boxes: Array[Rect2] = _read_boxes()
## 가까운 자리를 찾을 때 볼 걸음. 가까운 것부터
static var _steps: Array[Vector2] = _sort_steps()


## 건물이 차지하는 땅
static func land(building: StringName, at: Vector2) -> Rect2:
	return Rect2(at, to_vector(data["buildings"][building]["size"]))


## 처음에 권하는 자리
static func slot(building: StringName) -> Vector2:
	return to_vector(data["buildings"][building]["slot"])


## 이 땅이 완전히 들어가는 동네의 번호. 없으면 -1
static func block_of(rect: Rect2) -> int:
	for i: int in _blocks.size():
		if _block_boxes[i].encloses(rect) and _is_inside(rect, _blocks[i]):
			return i
	return -1


## 이 자리에 놓을 수 있는지. 땅이 동네 하나 안에 다 들어가고 다른 건물과 떨어져야 한다. spots에 자기 자리가 있어도 된다.
static func can_place(building: StringName, at: Vector2, spots: Dictionary[StringName, Vector2]) -> bool:
	var rect: Rect2 = land(building, at)
	if block_of(rect) < 0:
		return false
	for other: StringName in spots:
		if other != building and _gap(rect, land(other, spots[other])) <= BUILDING_GAP:
			return false
	return true


## wanted에서 가장 가까운 놓을 수 있는 자리. 찾는 거리 안에 없으면 Vector2.INF
static func nearest(building: StringName, wanted: Vector2, spots: Dictionary[StringName, Vector2]) -> Vector2:
	for step: Vector2 in _steps:
		if can_place(building, wanted.round() + step, spots):
			return wanted.round() + step
	return Vector2.INF


## 보이는 집, 마당의 물건, 움직이지 않는 것. 비킨 집에 작은 집이 있으면 겹치지 않는 것만 대신 넣는다.
static func shown(spots: Dictionary[StringName, Vector2]) -> Array[Dictionary]:
	var things: Array[Dictionary] = []
	things.assign(data["fixed"])
	var blocks: Dictionary[StringName, int] = {}
	for building: StringName in spots:
		blocks[building] = block_of(land(building, spots[building]))
	for house: Dictionary in data["houses"]:
		if not _is_hidden(house, spots, blocks):
			things.append(house)
			continue
		for small: Dictionary in house["small"]:
			if not _is_hidden(small, spots, blocks):
				things.append(small)
	for thing: Dictionary in data["yard"]:
		if not _is_hidden(thing, spots, blocks):
			things.append(thing)
	return things


## 이 건물이 at에 서면 비킬 집이나 마당의 물건인지. 움직이지 않는 것은 비키지 않는다
static func gives_way(thing: Dictionary, building: StringName, at: Vector2) -> bool:
	return "foot" in thing and _is_hidden(thing, {building: at}, {building: block_of(land(building, at))})


## 집이나 마당의 물건 하나가 건물 때문에 비키는지. 길 건너 다른 동네의 집은 앞마당에 걸려도 그대로 둔다.
static func _is_hidden(thing: Dictionary, spots: Dictionary[StringName, Vector2], blocks: Dictionary[StringName, int]) -> bool:
	var foot: PackedVector2Array = _polygon(thing["foot"])
	for building: StringName in spots:
		if _overlap(foot, land(building, spots[building]).grow(data["margin"])) > LAND_OVERLAP:
			return true
		if int(thing["block"]) == blocks[building]:
			var front: Rect2 = to_rect(data["buildings"][building]["front"])
			front.position += spots[building]
			if _overlap(foot, front) > FRONT_OVERLAP:
				return true
	return false


## 네모의 네 귀퉁이가 동네 안에 있고, 동네의 움푹한 곳이 네모 안으로 들어오지 않으면 다 들어간 것이다
static func _is_inside(rect: Rect2, block: PackedVector2Array) -> bool:
	for corner: Vector2 in _corners(rect):
		if not Geometry2D.is_point_in_polygon(corner, block):
			return false
	for point: Vector2 in block:
		if rect.has_point(point):
			return false
	return true


static func _read_blocks() -> Array[PackedVector2Array]:
	var blocks: Array[PackedVector2Array] = []
	for block: Array in data["blocks"]:
		blocks.append(_polygon(block))
	return blocks


static func _read_boxes() -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for block: PackedVector2Array in _blocks:
		var box: Rect2 = Rect2(block[0], Vector2.ZERO)
		for point: Vector2 in block:
			box = box.expand(point)
		boxes.append(box)
	return boxes


## 거리가 같으면 왼쪽, 그다음 위쪽이 먼저다
static func _sort_steps() -> Array[Vector2]:
	var steps: Array[Vector2] = []
	for x: int in range(-SNAP_REACH, SNAP_REACH + 1, SNAP_STEP):
		for y: int in range(-SNAP_REACH, SNAP_REACH + 1, SNAP_STEP):
			steps.append(Vector2(x, y))
	steps.sort_custom(func(one: Vector2, other: Vector2) -> bool:
		if one.length_squared() != other.length_squared():
			return one.length_squared() < other.length_squared()
		return one < other)
	return steps


## 두 네모 사이의 거리. 겹치면 0
static func _gap(one: Rect2, other: Rect2) -> float:
	return (one.position - other.end).max(other.position - one.end).max(Vector2.ZERO).length()


static func to_vector(numbers: Array) -> Vector2:
	return Vector2(numbers[0], numbers[1])


static func to_rect(numbers: Array) -> Rect2:
	return Rect2(numbers[0], numbers[1], numbers[2], numbers[3])


static func _overlap(foot: PackedVector2Array, rect: Rect2) -> float:
	return _area(Geometry2D.intersect_polygons(foot, _corners(rect)))


static func _corners(rect: Rect2) -> PackedVector2Array:
	return [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]


static func _polygon(points: Array) -> PackedVector2Array:
	var polygon: PackedVector2Array = []
	for point: Array in points:
		polygon.append(to_vector(point))
	return polygon


static func _area(polygons: Array[PackedVector2Array]) -> float:
	var total: float = 0.0
	for polygon: PackedVector2Array in polygons:
		var doubled: float = 0.0
		for i: int in polygon.size():
			doubled += polygon[i].cross(polygon[(i + 1) % polygon.size()])
		total += absf(doubled) / 2.0
	return total
