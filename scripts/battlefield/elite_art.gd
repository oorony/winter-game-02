class_name EliteArt
extends RefCounted
## 정예의 도트 그림. 무엇이 몇 장인지는 elites.json에 적혀 있다. 병사(SoldierArt)와 달리 서기, 걷기, 공격이 따로 된 파일이고, 공격이 여러 가지면 번갈아 쓴다.
## 장 번호는 병사처럼 하나로 센다: 서기 1장, 걷기, 공격 파일, 스킬 파일의 장 차례.
## 전투를 바꾸지 않는다. 때리는 순간은 전투가 정하고, 그림은 거기에 맞춘다.

const SHEET: JSON = preload("res://assets/art/units/elites.json")
## 유닛마다 [서기, 걷기, 공격, 조준하는 스킬]. 스킬 그림은 없을 수도 있다
const PICTURES: Dictionary[StringName, Array] = {
	&"theresia": [preload("res://assets/art/units/axe_queen_stand.png"), preload("res://assets/art/units/axe_queen_walk.png"), preload("res://assets/art/units/axe_queen_attack.png")],
	&"nicole": [preload("res://assets/art/units/crossbow_woman_stand.png"), preload("res://assets/art/units/crossbow_woman_walk.png"), preload("res://assets/art/units/crossbow_woman_shot.png"), preload("res://assets/art/units/crossbow_woman_strong.png")],
	&"edwin": [preload("res://assets/art/units/archer_man_stand.png"), preload("res://assets/art/units/archer_man_walk.png"), preload("res://assets/art/units/archer_man_shot.png"), preload("res://assets/art/units/archer_man_strong.png")],
	&"martin": [preload("res://assets/art/units/spearman_stand.png"), preload("res://assets/art/units/spearman_walk.png"), preload("res://assets/art/units/spearman_attack.png"), preload("res://assets/art/units/spearman_strong.png")],
	&"seolo": [preload("res://assets/art/units/magpie_woman_stand.png"), preload("res://assets/art/units/magpie_woman_walk.png"), preload("res://assets/art/units/magpie_woman_attack.png")],
	&"peter": [preload("res://assets/art/units/carpenter_stand.png"), preload("res://assets/art/units/carpenter_walk.png"), preload("res://assets/art/units/carpenter_attack.png")],
	&"miner": [preload("res://assets/art/units/miner_stand.png"), preload("res://assets/art/units/miner_walk.png"), preload("res://assets/art/units/miner_attack.png")],
	&"bastian": [preload("res://assets/art/units/gate_guard_stand.png"), preload("res://assets/art/units/gate_guard_walk.png"), preload("res://assets/art/units/gate_guard_attack.png")],
	&"apothecary": [preload("res://assets/art/units/apothecary_stand.png"), preload("res://assets/art/units/apothecary_walk.png"), preload("res://assets/art/units/apothecary_attack.png"), preload("res://assets/art/units/apothecary_skill.png")],
}
## 숫자를 elites.json이 아니라 자기 파일에 적은 정예
const OWN_SHEETS: Dictionary[StringName, JSON] = {
	&"peter": preload("res://assets/art/units/carpenter.json"), &"miner": preload("res://assets/art/units/miner.json"), &"bastian": preload("res://assets/art/units/gate_guard.json"),
	&"apothecary": preload("res://assets/art/units/apothecary.json"),
}
## 스킬에서 무기 앞으로 뻗는 기운. 몸의 칸보다 길어서 따로 된 그림이고, 몸 위에 겹쳐 그린다
const BEAMS: Dictionary[StringName, Texture2D] = {&"martin": preload("res://assets/art/units/spearman_beam.png")}
## 쏘는 유닛의 화살. 칸은 날아가는 쪽 32개(아래부터 시계 방향), 줄은 평타와 스킬이고, 화살촉의 끝이 칸의 가운데다
const ARROWS: Dictionary[StringName, Texture2D] = {
	&"nicole": preload("res://assets/art/units/crossbow_woman_arrow.png"), &"edwin": preload("res://assets/art/units/archer_man_arrow.png"),
}
## 스킬 화살의 촉에서 불꽃 꼬리 끝까지의 길이 (px)
const TRAIL: float = 66.0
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
	return 1 + int(_facts(id)["walk"]) + _part_at(after + before, at)


## 조준하는 스킬의 그림이 있는지
static func has_strong(id: StringName) -> bool:
	return _facts(id).has("strong")


## 조준하는 스킬을 쓰는 동안의 장. shots_left: 남은 수, wait: 다음 한 번까지 남은 시간
## 조준은 처음부터 맞는 장의 앞까지, 이어서 칠 때는 맞는 장부터 반동 뒤에 again으로 돌아가 다시 맞기 앞까지 나온다
static func strong_frame(id: StringName, skill: SkillData, shots_left: int, wait: float) -> int:
	var swing: Dictionary = _facts(id)["strong"]
	if shots_left == skill.shots:
		return _strong_part(id, _before_hit(swing), 1.0 - wait / skill.aim_time)
	var kick: Array = _after_hit(swing).filter(func(part: Array) -> bool: return part[0] < swing["after"])
	var lift: Array = _before_hit(swing).filter(func(part: Array) -> bool: return part[0] >= swing["again"])
	return _strong_part(id, kick + lift, 1.0 - wait / skill.shot_gap)


## 마지막 한 번을 친 뒤의 장. left: 다음 평타까지 남은 시간
static func settle_frame(id: StringName, skill: SkillData, left: float) -> int:
	return _strong_part(id, _after_hit(_facts(id)["strong"]), 1.0 - left / settle_time(skill))


## 마지막 한 번을 친 뒤 다음 평타까지의 시간 (초)
static func settle_time(skill: SkillData) -> float:
	return skill.cooldown - skill.aim_time - skill.shot_gap * (skill.shots - 1)


static func _strong_part(id: StringName, parts: Array, progress: float) -> int:
	return 1 + int(_facts(id)["walk"]) + _swing_columns(id) + _part_at(parts, progress * _length(parts))


## 다음 공격을 하려고 무기를 드는 중인지. 아니면 때린 뒤의 동작이다
static func is_winding_up(id: StringName, left: float, cooldown: float, blows: int) -> bool:
	var before: float = _length(_before_hit(_swing(id, blows)))
	return left / cooldown <= before / (_length(_after_hit(_swing(id, blows - 1))) + before)


## feet: 발의 자리 (px), pictures: PICTURES와 칸이 같은 다른 모습. 비우면 보통 모습
static func draw(canvas: CanvasItem, id: StringName, feet: Vector2, way: SoldierArt.Way, frame: int, pictures: Array = PICTURES[id]) -> void:
	var walk: int = int(_facts(id)["walk"])
	var starts: Array[int] = [0, 1, 1 + walk, 1 + walk + _swing_columns(id)]
	var file: int = pictures.size() - 1
	while frame < starts[file]:
		file -= 1
	var column: int = frame - starts[file]
	var from: Rect2 = Rect2(Vector2(column, way) * _cell, Vector2.ONE * _cell)
	# 자리를 한 픽셀에 맞춰서 도트가 뭉개지지 않게 한다
	canvas.draw_texture_rect_region(pictures[file], Rect2((feet - _foot * Town.DOT).round(), from.size * Town.DOT), from)
	if file == 3 and beam_column(id, column) >= 0:
		var beam: Dictionary = _facts(id)["strong"]["beam"]
		var part: Rect2 = Rect2(Vector2(beam_column(id, column), way) * beam["cell"], Vector2.ONE * beam["cell"])
		canvas.draw_texture_rect_region(BEAMS[id], Rect2((feet - Vector2(beam["foot"][0], beam["foot"][1]) * Town.DOT).round(), part.size * Town.DOT), part)


## 스킬의 column번째 장에 겹칠 기운의 장. 없으면 -1
static func beam_column(id: StringName, column: int) -> int:
	if id not in BEAMS:
		return -1
	var beam: Dictionary = _facts(id)["strong"]["beam"]
	var at: int = column - int(beam["first"])
	return at if at >= 0 and at < beam["count"] else -1


## 쏘기 바로 앞 장에서 화살촉이 있는 곳. 발에서 잰 거리 (px)
static func muzzle_of(id: StringName, way: SoldierArt.Way, is_strong: bool) -> Vector2:
	var spot: Array = (_facts(id)["strong"] if is_strong else _facts(id))["muzzle"][way]
	return Vector2(spot[0], spot[1]) * Town.DOT


## 화살. tip: 화살촉의 끝 (px)
static func draw_arrow(canvas: CanvasItem, id: StringName, tip: Vector2, heading: Vector2, is_blazing: bool) -> void:
	var cell: float = SHEET.data["arrow"]["cell"]
	var from: Rect2 = Rect2(Vector2(SoldierArt.arrow_column(heading, SHEET.data["arrow"]["ways"]), int(is_blazing)) * cell, Vector2.ONE * cell)
	canvas.draw_texture_rect_region(ARROWS[id], Rect2((tip - from.size * Town.DOT / 2.0).round(), from.size * Town.DOT), from)


## 카드에 넣는 앞모습. 도트 크기를 지키려고 줄이지 않고, 칸이 작으면 머리와 어깨만 보인다
static func draw_portrait(canvas: CanvasItem, id: StringName, box: Rect2) -> void:
	var height: float = _facts(id)["body"][1] + PORTRAIT_MARGIN * 2.0
	var room: Vector2 = (box.size / Town.DOT).floor().min(Vector2.ONE * height)
	var from: Rect2 = Rect2(Vector2(_foot.x - floorf(room.x / 2.0), _foot.y + PORTRAIT_MARGIN - height), room)
	canvas.draw_texture_rect_region(PICTURES[id][0], Rect2((box.get_center() - room * Town.DOT / 2.0).round(), room * Town.DOT), from)


static func _facts(id: StringName) -> Dictionary:
	return OWN_SHEETS[id].data if id in OWN_SHEETS else SHEET.data["elites"][id]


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


## 공격 파일의 장 수
static func _swing_columns(id: StringName) -> int:
	return _facts(id)["swings"].reduce(func(sum: int, swing: Dictionary) -> int: return sum + swing["times"].size(), 0)


## 차례로 이은 장 가운데 at ms에 보일 장
static func _part_at(parts: Array, at: float) -> int:
	var i: int = 0
	while i < parts.size() - 1 and at >= parts[i][1] - 0.01:
		at -= parts[i][1]
		i += 1
	return int(parts[i][0])


static func _length(parts: Array) -> float:
	return parts.reduce(func(sum: float, part: Array) -> float: return sum + part[1], 0.0)
