class_name HitArt
extends RefCounted
## 때리는 순간의 타격감: 맞은 자리의 효과, 쏘는 순간의 고리, 땅의 먼지와 금, 그림이 잠깐 멈추는 시간.
## 도트 그림이 있는 병사와 정예만 쓴다. 숫자는 hits.json에 적혀 있다. 전투를 바꾸지 않는다.
## 맞은 자리 그림은 유닛마다 한 장이다. 줄은 보는 쪽 8개씩 한 묶음이고, 묶음은 평타(공격마다), 스킬, 쏘는 순간(평타, 스킬)의 차례다.

const SHEET: JSON = preload("res://assets/art/units/hits.json")
const PICTURES: Dictionary[StringName, Texture2D] = {
	&"slasher": preload("res://assets/art/units/hits/slasher_hit.png"), &"piercer": preload("res://assets/art/units/hits/piercer_hit.png"),
	&"crusher": preload("res://assets/art/units/hits/crusher_hit.png"), &"short_bowman": preload("res://assets/art/units/hits/short_bowman_hit.png"),
	&"long_bowman": preload("res://assets/art/units/hits/long_bowman_hit.png"), &"theresia": preload("res://assets/art/units/hits/axe_queen_hit.png"),
	&"nicole": preload("res://assets/art/units/hits/crossbow_woman_hit.png"), &"edwin": preload("res://assets/art/units/hits/archer_man_hit.png"),
	&"martin": preload("res://assets/art/units/hits/spearman_hit.png"), &"seolo": preload("res://assets/art/units/hits/magpie_woman_hit.png"),
	&"peter": preload("res://assets/art/units/hits/carpenter_hit.png"), &"miner": preload("res://assets/art/units/hits/miner_hit.png"),
}
## 땅에 그리는 것. 줄은 작은 것부터다
const GROUNDS: Dictionary[StringName, Texture2D] = {
	&"dust": preload("res://assets/art/units/hits/dust.png"), &"burst": preload("res://assets/art/units/hits/burst.png"),
	&"crack": preload("res://assets/art/units/hits/crack.png"), &"miner_crack": preload("res://assets/art/units/hits/miner_crack.png"),
}
## 쇠를 친 불꽃. 바스티안의 도발과 방패로 치기에 쓴다
const CLANG: Texture2D = preload("res://assets/art/units/hits/gate_guard_clang.png")
## 땅에 남는 금. 그려진 채로 있다가 옅어진다
const CRACKS: Array[StringName] = [&"crack", &"miner_crack"]
## 멈추는 시간은 공격 간격의 이만큼을 넘지 않는다. 공격이 아주 빨라져도 다음 동작이 보인다
const STOP_LIMIT: float = 0.3

static var _cell: float = SHEET.data["cell"]
static var _frame_time: float = SHEET.data["ms"] / 1000.0


static func has(id: StringName) -> bool:
	return id in PICTURES or EliteArt.OWN_SHEETS.has(id)


## 유닛의 숫자. 자기 파일이 있는 정예는 거기에 적혀 있다
static func _facts(id: StringName) -> Dictionary:
	return EliteArt.OWN_SHEETS[id].data["hits"] if id in EliteArt.OWN_SHEETS else SHEET.data["units"][id]


## 이번 공격의 숫자: stop(멈추는 ms), lean(몸이 실리는 도트. 음수면 뒤로 밀림), dust와 ground(먼지와 땅의 크기, -1이면 없음), block(맞은 자리 그림의 묶음), hurt(맞은 적이 하는 동작)
## blows: 지금까지 때린 수
static func blow_of(id: StringName, is_strong: bool, blows: int) -> Dictionary:
	var facts: Dictionary = _facts(id)
	var kinds: int = facts["stop"].size()
	if is_strong and facts.has("strong"):
		return facts["strong"].merged({"block": kinds, "hurt": EnemyArt.Hurt.SIDE})
	var turn: int = posmod(blows - 1, kinds)
	var hurt: EnemyArt.Hurt = EnemyArt.Hurt[facts["hurt"][turn].to_upper()] if facts.has("hurt") else EnemyArt.Hurt.SIDE
	return {"hurt": hurt, "stop": facts["stop"][turn], "lean": facts["lean"][turn], "dust": facts["dust"][turn], "ground": facts["ground"][turn], "block": turn}


## 쏘는 순간의 고리가 있는 묶음. 맞은 자리의 묶음 뒤에 같은 차례로 있다
static func release_block(id: StringName, block: int) -> int:
	var facts: Dictionary = _facts(id)
	return block + facts["stop"].size() + int(facts.has("strong"))


## 땅을 찍는 효과(타격병)의 가운데가 상대의 발에서 떨어진 높이 (px). 고리가 땅에 붙어 보이게, 상대의 키와 상관없이 발에 맞춘다. 몸에 맞추는 효과는 -1
static func height_above_feet(id: StringName) -> float:
	var facts: Dictionary = _facts(id)
	return facts["above_feet"] * Town.DOT if facts.has("above_feet") else -1.0


## 때린 뒤 stop초 동안은 맞는 장에 멈추고, 늦은 만큼 뒤의 장을 빨리 넘긴다. 그래서 공격 간격은 그대로다.
## left: 다시 때리기까지 남은 시간. 돌려주는 것은 그림을 고를 때 쓸 남은 시간
static func held(left: float, cooldown: float, stop: float) -> float:
	var hold: float = minf(stop, cooldown * STOP_LIMIT)
	return cooldown if cooldown - left < hold else left * cooldown / (cooldown - hold)


## direction에 가장 가까운 쪽
static func way_of(direction: Vector2) -> SoldierArt.Way:
	return posmod(roundi(Vector2.DOWN.angle_to(direction) / (PI / 4.0)), SoldierArt.Way.size()) as SoldierArt.Way


## 병사의 활과 석궁이 있는 곳. 발에서 잰 거리 (px). 정예는 EliteArt에 있다
static func muzzle_of(id: StringName, way: SoldierArt.Way) -> Vector2:
	var spot: Array = _facts(id)["muzzle"][way]
	return Vector2(spot[0], spot[1]) * Town.DOT


## 맞은 자리나 쏘는 순간의 효과가 보이는 시간 (초)
static func hit_time() -> float:
	return SHEET.data["frames"] * _frame_time


## 이 유닛이 때린 땅에 남는 작은 금. 없으면 비어 있다
static func crack_of(id: StringName) -> StringName:
	return &"miner_crack" if _facts(id).has("crack") else &""


## 땅의 먼지, 튀는 흙, 금이 보이는 시간 (초)
static func ground_time(kind: StringName) -> float:
	if kind == &"miner_crack":
		return _facts(&"miner")["crack"]["stay"] / 1000.0
	return SHEET.data["ground"]["crack_ms"] / 1000.0 if kind == &"crack" else SHEET.data["ground"][kind] * _frame_time


## at: 효과의 가운데 (px). 도트가 뭉개지지 않게 돌리지 않고, 보는 쪽마다 따로 그린 줄을 쓴다
static func draw_hit(canvas: CanvasItem, id: StringName, block: int, way: SoldierArt.Way, at: Vector2, age: float) -> void:
	var column: int = mini(floori(age / _frame_time), int(SHEET.data["frames"]) - 1)
	_draw_cell(canvas, PICTURES[id], Vector2(column, block * SoldierArt.Way.size() + way), _cell, at, Vector2.ONE * _cell / 2.0)


## feet: 땅의 자리 (px). 금은 그려진 채로 있다가 절반이 지나면 옅어진다
static func draw_ground(canvas: CanvasItem, kind: StringName, row: int, feet: Vector2, age: float) -> void:
	var facts: Dictionary = SHEET.data["ground"]
	var is_crack: bool = kind in CRACKS
	var column: int = mini(floori(age / _frame_time), int(facts[&"crack" if is_crack else kind]) - 1)
	var strength: float = minf(2.0 - 2.0 * age / ground_time(kind), 1.0) if is_crack else 1.0
	_draw_cell(canvas, GROUNDS[kind], Vector2(column, row), facts["cell"], feet, Vector2(facts["foot"][0], facts["foot"][1]), Color(1.0, 1.0, 1.0, strength))


## 쇠를 친 불꽃과 소리 줄기. row: 방패를 친 차례
static func draw_clang(canvas: CanvasItem, row: int, at: Vector2, age: float) -> void:
	var facts: Dictionary = TauntView.SHEET.data["skill"]["clang"]
	if age >= 0.0 and age < clang_time():
		_draw_cell(canvas, CLANG, Vector2(floori(age * 1000.0 / facts["ms"]), row), facts["cell"], at, Vector2.ONE * facts["cell"] / 2.0)


static func clang_time() -> float:
	var facts: Dictionary = TauntView.SHEET.data["skill"]["clang"]
	return facts["count"] * facts["ms"] / 1000.0


static func _draw_cell(canvas: CanvasItem, picture: Texture2D, spot: Vector2, cell: float, at: Vector2, middle: Vector2, shade: Color = Color.WHITE) -> void:
	var from: Rect2 = Rect2(spot * cell, Vector2.ONE * cell)
	canvas.draw_texture_rect_region(picture, Rect2((at - middle * Town.DOT).round(), from.size * Town.DOT), from, shade)
