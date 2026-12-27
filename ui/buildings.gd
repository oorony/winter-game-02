class_name Buildings
extends RefCounted
## 마을 건물에 배정한 사람 수. 화면은 없다. 배정한 사람을 더한 수는 항상 Village.workers와 같다.

enum Kind { CASTLE, TRAINING, INN, BUILDER, FORGE }

const NAMES: Dictionary[Kind, String] = {
	Kind.CASTLE: "왕의 건물", Kind.TRAINING: "훈련소", Kind.INN: "여관", Kind.BUILDER: "건설소",
	Kind.FORGE: "대장간",
}
## 배정하면 좋아지는 것. 여기에 없는 건물에는 배정할 수 없다
const WORK: Dictionary[Kind, String] = {
	Kind.TRAINING: "훈련된 병사가 강해짐",
	Kind.BUILDER: "건물을 짓고 성벽을 고침",
}

var village: Village
## 다 지은 건물. 여기에 없으면 빈터다
var built: Array[Kind] = [Kind.CASTLE, Kind.TRAINING, Kind.INN, Kind.BUILDER]
var _workers: Dictionary[Kind, int] = {}


func _init(new_village: Village) -> void:
	village = new_village
	village.changed.connect(_drop_missing)


func is_built(kind: Kind) -> bool:
	return kind in built


func workers_at(kind: Kind) -> int:
	return _workers.get(kind, 0)


## 농사짓던 사람 한 명을 배정한다. 자리나 사람이 없으면 바꾸지 않고 false.
func add(kind: Kind) -> bool:
	if not can_add(kind):
		return false
	_set_workers(kind, workers_at(kind) + 1)
	return true


## 한 명을 빼서 농사로 돌려보낸다. 배정한 사람이 없으면 false.
func remove(kind: Kind) -> bool:
	if workers_at(kind) == 0:
		return false
	_set_workers(kind, workers_at(kind) - 1)
	return true


## 다 지었고 사람을 보내 할 일이 있는 건물인지
func is_open(kind: Kind) -> bool:
	return is_built(kind) and kind in WORK


func can_add(kind: Kind) -> bool:
	return is_open(kind) and workers_at(kind) < village.rules.workers_per_building and village.farmers() > 0


func total() -> int:
	var sum: int = 0
	for count: int in _workers.values():
		sum += count
	return sum


func _set_workers(kind: Kind, count: int) -> void:
	_workers[kind] = count
	village.assign(total())


## 인구가 줄어 일할 사람이 모자라면 사람이 많은 건물부터 한 명씩 뺀다.
func _drop_missing() -> void:
	while total() > village.workers:
		var most: Kind = _workers.keys()[0]
		for kind: Kind in _workers:
			if _workers[kind] > _workers[most]:
				most = kind
		_workers[most] -= 1
