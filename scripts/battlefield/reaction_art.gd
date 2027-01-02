class_name ReactionArt
extends RefCounted
## 아군이 맞고 쓰러지는 그림. 장마다의 시간은 hurts.json에 적혀 있고 모두 같다. 설오는 까치가 함께 움직여서 MagpieArt에 따로 있다.
## 그림은 보는 쪽 8줄씩 한 묶음이고, 묶음은 어디에서 맞았는지다. 밀리는 거리는 그림 안에 있어서 유닛의 자리는 옮기지 않는다.

const SHEET: JSON = preload("res://assets/art/units/hurts.json")
const HURT: StringName = &"hurt"
const DEATH: StringName = &"death"
const PICTURES: Dictionary[StringName, Dictionary] = {
	&"slasher": {HURT: preload("res://assets/art/units/slasher_hurt.png"), DEATH: preload("res://assets/art/units/slasher_death.png")},
	&"piercer": {HURT: preload("res://assets/art/units/piercer_hurt.png"), DEATH: preload("res://assets/art/units/piercer_death.png")},
	&"crusher": {HURT: preload("res://assets/art/units/crusher_hurt.png"), DEATH: preload("res://assets/art/units/crusher_death.png")},
	&"short_bowman": {HURT: preload("res://assets/art/units/short_bowman_hurt.png"), DEATH: preload("res://assets/art/units/short_bowman_death.png")},
	&"long_bowman": {HURT: preload("res://assets/art/units/long_bowman_hurt.png"), DEATH: preload("res://assets/art/units/long_bowman_death.png")},
	&"martin": {HURT: preload("res://assets/art/units/spearman_hurt.png"), DEATH: preload("res://assets/art/units/spearman_death.png")},
	&"nicole": {HURT: preload("res://assets/art/units/crossbow_woman_hurt.png"), DEATH: preload("res://assets/art/units/crossbow_woman_death.png")},
	&"edwin": {HURT: preload("res://assets/art/units/archer_man_hurt.png"), DEATH: preload("res://assets/art/units/archer_man_death.png")},
	&"peter": {HURT: preload("res://assets/art/units/carpenter_hurt.png"), DEATH: preload("res://assets/art/units/carpenter_death.png")},
	&"miner": {HURT: preload("res://assets/art/units/miner_hurt.png"), DEATH: preload("res://assets/art/units/miner_death.png")},
	&"bastian": {HURT: preload("res://assets/art/units/gate_guard_hurt.png"), DEATH: preload("res://assets/art/units/gate_guard_death.png")},
	&"apothecary": {HURT: preload("res://assets/art/units/apothecary_hurt.png"), DEATH: preload("res://assets/art/units/apothecary_death.png")},
}


static func has(unit: UnitData) -> bool:
	return unit.id in PICTURES


## 동작의 길이 (초)
static func length_of(act: StringName) -> float:
	return SHEET.data[act]["times"].reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0) / 1000.0


## 시작하고 age초가 지났을 때의 장. 끝나면 마지막 장에 머문다
static func frame_at(times: Array, age: float) -> int:
	var left: float = age * 1000.0
	var frame: int = 0
	while frame < times.size() - 1 and left >= times[frame] - 0.01:
		left -= times[frame]
		frame += 1
	return frame


## side: EnemyArt.side_of()가 준, 맞은 쪽 8개. 쓰러지는 그림은 네 쪽뿐이라 비스듬한 것은 가까운 쪽에 넣는다
static func block_of(act: StringName, side: int) -> int:
	return side * SHEET.data[act]["sides"].size() / SoldierArt.Way.size()


static func draw(canvas: CanvasItem, id: StringName, act: StringName, feet: Vector2, way: SoldierArt.Way, side: int, age: float) -> void:
	var sheet: Dictionary = (SoldierArt.SHEET if id in SoldierArt.PICTURES else EliteArt.SHEET).data
	var size: Vector2 = Vector2.ONE * sheet["cell"]
	var spot: Vector2 = Vector2(frame_at(SHEET.data[act]["times"], age), block_of(act, side) * SoldierArt.Way.size() + way)
	# 자리를 한 픽셀에 맞춰서 도트가 뭉개지지 않게 한다
	canvas.draw_texture_rect_region(PICTURES[id][act], Rect2((feet - Vector2(sheet["foot"][0], sheet["foot"][1]) * Town.DOT).round(), size * Town.DOT), Rect2(spot * size, size))
