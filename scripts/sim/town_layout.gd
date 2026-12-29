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

static var data: Dictionary = SHEET.data


## 건물이 차지하는 땅
static func land(building: StringName, at: Vector2) -> Rect2:
	return Rect2(at, to_vector(data["buildings"][building]["size"]))


## 처음에 권하는 자리
static func slot(building: StringName) -> Vector2:
	return to_vector(data["buildings"][building]["slot"])


## 이 땅이 완전히 들어가는 동네의 번호. 없으면 -1
static func block_of(rect: Rect2) -> int:
	for i: int in data["blocks"].size():
		if _area(Geometry2D.clip_polygons(_corners(rect), _polygon(data["blocks"][i]))) < 0.01:
			return i
	return -1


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
