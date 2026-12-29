class_name TownTodo
extends RefCounted
## 오늘 할 일의 순서와, 무엇을 지나갔는지. 화면은 없다. 규칙은 docs/town-ui.md 3번

## 적은 순서대로 버튼에 뜬다
enum Kind { INN, TRAINING, PAPERS, SCOUT, FORGE, BUILDER }

## 지금 할 수 있는 일
var _ready_now: Array[Kind] = []
var _passed: Array[Kind] = []


## 할 수 있는 일이 바뀔 때마다 부른다. 이미 한 일은 지나간 목록에서도 사라진다.
func update(ready_now: Array[Kind]) -> void:
	_ready_now = ready_now
	_passed = _passed.filter(func(kind: Kind) -> bool: return kind in ready_now)


## 버튼에 띄울 일. 더 없으면 -1
func current() -> int:
	for kind: Kind in Kind.values():
		if kind in _ready_now and kind not in _passed:
			return kind
	return -1


## 한 번 누른 일은 하지 않아도 지나간 것으로 친다.
func pass_by(kind: Kind) -> void:
	if kind in _ready_now and kind not in _passed:
		_passed.append(kind)


## 지나갔지만 아직 할 수 있는 일
func left_behind() -> Array[Kind]:
	return _passed


func new_day() -> void:
	_passed.clear()
