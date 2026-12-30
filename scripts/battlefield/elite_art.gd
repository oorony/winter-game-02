class_name EliteArt
extends RefCounted
## 정예의 도트 그림. 무엇이 몇 장인지는 elites.json에 적혀 있다. 병사(SoldierArt)와 달리 서기, 걷기, 공격이 따로 된 파일이고, 공격이 여러 가지면 번갈아 쓴다.
## 장 번호는 병사처럼 하나로 센다: 서기 1장, 걷기, 공격 파일의 장 차례.
## 전투를 바꾸지 않는다. 때리는 순간은 전투가 정하고, 그림은 거기에 맞춘다.

const SHEET: JSON = preload("res://assets/art/units/elites.json")
## 유닛마다 [서기, 걷기, 공격]
const PICTURES: Dictionary[StringName, Array] = {
	&"theresia": [preload("res://assets/art/units/axe_queen_stand.png"), preload("res://assets/art/units/axe_queen_walk.png"), preload("res://assets/art/units/axe_queen_attack.png")],
	&"nicole": [preload("res://assets/art/units/crossbow_woman_stand.png"), preload("res://assets/art/units/crossbow_woman_walk.png"), preload("res://assets/art/units/crossbow_woman_shot.png")],
}
## 카드의 작은 그림에서 머리 위와 발밑에 남길 칸 (도트)
const PORTRAIT_MARGIN: float = 4.0

static var _cell: float = SHEET.data["cell"]
static var _foot: Vector2 = Vector2(SHEET.data["foot"][0], SHEET.data["foot"][1])


static func has(unit: UnitData) -> bool:
	return unit.id in PICTURES


## 무기를 뺀 몸의 크기 (px). 누르는 곳과 체력 줄의 자리가 이것을 따른다
static func body_of(id: StringName) -> Vector2:
	var body: Array = _facts(id)["body"]
	return Vector2(body[0], body[1]) * Town.DOT


## 걸은 거리에 맞는 걷기 장. 발이 땅에서 미끄러지지 않는다
static func walk_frame(id: StringName, walked: float) -> int:
	var facts: Dictionary = _facts(id)
	return 1 + posmod(floori(walked / facts["stride"] * facts["walk"]), int(facts["walk"]))


## 다시 때리기까지 left초 남았을 때의 공격 장. blows: 지금까지 때린 수
## 방금 때린 공격의 맞는 장부터 끝까지 나오고, 이어서 다음 공격의 처음부터 맞기 바로 앞 장까지 나온다. 공격 간격이 그림의 길이와 다르면 늘리거나 줄여서 맞춘다
static func attack_frame(id: StringName, left: float, cooldown: float, blows: int) -> int:
	var after: Array = _after_hit(_swing(id, blows - 1))
	var before: Array = _before_hit(_swing(id, blows))
	var at: float = (1.0 - left / cooldown) * (_length(after) + _length(before))
	var parts: Array = after + before
	var i: int = 0
	while i < parts.size() - 1 and at >= parts[i][1] - 0.01:
		at -= parts[i][1]
		i += 1
	return 1 + int(_facts(id)["walk"]) + int(parts[i][0])


## 다음 공격을 하려고 무기를 드는 중인지. 아니면 때린 뒤의 동작이다
static func is_winding_up(id: StringName, left: float, cooldown: float, blows: int) -> bool:
	var before: float = _length(_before_hit(_swing(id, blows)))
	return left / cooldown <= before / (_length(_after_hit(_swing(id, blows - 1))) + before)


## feet: 발의 자리 (px)
static func draw(canvas: CanvasItem, id: StringName, feet: Vector2, way: SoldierArt.Way, frame: int) -> void:
	var walk: int = int(_facts(id)["walk"])
	var file: int = 0 if frame == SoldierArt.STAND else (1 if frame <= walk else 2)
	var column: int = [0, frame - 1, frame - 1 - walk][file]
	var from: Rect2 = Rect2(Vector2(column, way) * _cell, Vector2.ONE * _cell)
	# 자리를 한 픽셀에 맞춰서 도트가 뭉개지지 않게 한다
	canvas.draw_texture_rect_region(PICTURES[id][file], Rect2((feet - _foot * Town.DOT).round(), from.size * Town.DOT), from)


## 카드에 넣는 앞모습. 도트 크기를 지키려고 줄이지 않고, 칸이 작으면 머리와 어깨만 보인다
static func draw_portrait(canvas: CanvasItem, id: StringName, box: Rect2) -> void:
	var height: float = _facts(id)["body"][1] + PORTRAIT_MARGIN * 2.0
	var room: Vector2 = (box.size / Town.DOT).floor().min(Vector2.ONE * height)
	var from: Rect2 = Rect2(Vector2(_foot.x - floorf(room.x / 2.0), _foot.y + PORTRAIT_MARGIN - height), room)
	canvas.draw_texture_rect_region(PICTURES[id][0], Rect2((box.get_center() - room * Town.DOT / 2.0).round(), room * Town.DOT), from)


static func _facts(id: StringName) -> Dictionary:
	return SHEET.data["elites"][id]


static func _swing(id: StringName, blow: int) -> Dictionary:
	var swings: Array = _facts(id)["swings"]
	return swings[posmod(blow, swings.size())]


## 맞는 장부터 끝까지 [파일에서의 장, ms]
static func _after_hit(swing: Dictionary) -> Array:
	return _parts(swing).filter(func(part: Array) -> bool: return part[0] >= swing["hit"])


static func _before_hit(swing: Dictionary) -> Array:
	return _parts(swing).filter(func(part: Array) -> bool: return part[0] < swing["hit"])


static func _parts(swing: Dictionary) -> Array:
	return range(swing["times"].size()).map(func(i: int) -> Array: return [swing["first"] + i, swing["times"][i]])


static func _length(parts: Array) -> float:
	return parts.reduce(func(sum: float, part: Array) -> float: return sum + part[1], 0.0)
